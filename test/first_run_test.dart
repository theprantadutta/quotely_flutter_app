import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quotely_flutter_app/components/onboarding_card_slot.dart';
import 'package:quotely_flutter_app/components/quote_widget_intro.dart';
import 'package:quotely_flutter_app/constants/shared_preference_keys.dart';
import 'package:quotely_flutter_app/dtos/quote_dto.dart';
import 'package:quotely_flutter_app/navigation/routes.dart';
import 'package:quotely_flutter_app/riverpods/scene_providers.dart';
import 'package:quotely_flutter_app/riverpods/today_quote_of_the_day_provider.dart';
import 'package:quotely_flutter_app/screens/notifications_onboarding_screen.dart';
import 'package:quotely_flutter_app/screens/widget_onboarding_screen.dart';
import 'package:quotely_flutter_app/services/app_analytics.dart';
import 'package:quotely_flutter_app/services/first_quote.dart';
import 'package:quotely_flutter_app/services/first_run.dart';
import 'package:quotely_flutter_app/services/first_run_cards.dart';
import 'package:quotely_flutter_app/services/install_cohort.dart';
import 'package:quotely_flutter_app/services/notification_service.dart';
import 'package:quotely_flutter_app/services/starter_path.dart';
import 'package:quotely_flutter_app/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What a completed old onboarding leaves behind.
const _completedOnboarding = <String, Object>{
  kInstallCohortKey: 'existing',
  kOnboardingShownKey: true,
  'hasSeenOnboarding': true,
  kHasSelectedInterestsKey: true,
  kHasSeenNotificationPrompt: true,
  kNotificationsInitializedKey: true,
};

/// Main() then the router, as a launch runs them.
Future<(SharedPreferences, String?)> _launch(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  await NotificationService.resolveDefaults();
  final p = await SharedPreferences.getInstance();
  return (p, await FirstRun.redirect(p));
}

/// Analytics events, as heard on the device.
List<AppEvent> _record() {
  final events = <AppEvent>[];
  final sub = AppEvents.stream.listen(events.add);
  addTearDown(sub.cancel);
  return events;
}

class _Clock {
  DateTime now = DateTime(2026, 11, 24, 9);
  void nextDay() => now = now.add(const Duration(days: 1));
}

/// Cards for a content-first install on its install day.
Future<(FirstRunCards, _Clock)> _cards({
  Map<String, Object> prefs = const {},
  bool widgets = true,
}) async {
  SharedPreferences.setMockInitialValues({
    kInstallCohortKey: 'new',
    kFirstRunFlowKey: 'content_first',
    ...prefs,
  });
  final clock = _Clock();
  final cards = FirstRunCards(
    clock: () => clock.now,
    widgetsSupported: widgets,
  );
  await cards.attach(
    await SharedPreferences.getInstance(),
    events: const Stream.empty(),
  );
  return (cards, clock);
}

Future<void> _read(FirstRunCards cards, int n) async {
  for (var i = 0; i < n; i++) {
    await cards.onEvent('item_viewed', {'kind': 'quote'});
  }
}

void main() {
  setUp(() {
    FirstRun.debugReset();
    FirstContent.debugReset();
    QuoteWidgetIntro.debugReset();
  });

  group('first-run routing', () {
    test('a fresh install goes straight to Today', () async {
      final (prefs, target) = await _launch({});
      expect(target, isNull);
      expect(FirstRun.current, FirstRunFlow.contentFirst);
      expect(FirstRun.isContentFirst, isTrue);
      expect(prefs.getString(kFirstRunFlowKey), 'content_first');
      // Still a new install for the starter path.
      expect(InstallCohort.isNew(prefs), isTrue);
    });

    test('content first sticks, and never shows the old pages', () async {
      final (prefs, _) = await _launch({});
      // Nothing set up yet, launch after launch.
      FirstRun.debugReset();
      expect(await FirstRun.redirect(prefs), isNull);
      FirstRun.debugReset();
      expect(await FirstRun.redirect(prefs), isNull);
      expect(prefs.getBool(kHasSelectedInterestsKey), isNull);
      expect(prefs.getBool(kHasSeenNotificationPrompt), isNull);
      expect(FirstRun.current, FirstRunFlow.contentFirst);
    });

    test('someone who finished onboarding sees no change', () async {
      final (prefs, target) = await _launch(_completedOnboarding);
      expect(target, isNull);
      expect(FirstRun.current, FirstRunFlow.legacy);
      expect(prefs.getString(kFirstRunFlowKey), 'legacy');
    });

    test('a 3.4+ install that finished onboarding stays legacy', () async {
      final (_, target) = await _launch({
        ..._completedOnboarding,
        kInstallCohortKey: 'new',
      });
      expect(target, isNull);
      expect(FirstRun.current, FirstRunFlow.legacy);
    });

    test('someone halfway through the old pages finishes them', () async {
      // Saw the welcome pages, left on the interest picker.
      var (prefs, target) = await _launch({
        kInstallCohortKey: 'new',
        kOnboardingShownKey: true,
      });
      expect(FirstRun.current, FirstRunFlow.legacy);
      expect(target, Routes.interests);

      await prefs.setBool(kHasSelectedInterestsKey, true);
      expect(await FirstRun.redirect(prefs), Routes.notificationsOnboarding);

      await prefs.setBool(kHasSeenNotificationPrompt, true);
      expect(await FirstRun.redirect(prefs), isNull);
    });

    test('the legacy gates, in the old order', () async {
      SharedPreferences.setMockInitialValues({
        kFirstRunFlowKey: 'legacy',
        kInstallCohortKey: 'existing',
      });
      final prefs = await SharedPreferences.getInstance();
      expect(FirstRun.legacyGate(prefs), Routes.onboarding);
      // The router marks the welcome pages shown on the way there.
      expect(await FirstRun.redirect(prefs), Routes.onboarding);
      expect(prefs.getBool(kOnboardingShownKey), isTrue);
      expect(await FirstRun.redirect(prefs), Routes.interests);
    });

    test('an install that ran a version before 3.4.0 is legacy', () async {
      SharedPreferences.setMockInitialValues({kInstallCohortKey: 'existing'});
      final prefs = await SharedPreferences.getInstance();
      expect(FirstRun.decide(prefs), FirstRunFlow.legacy);
    });

    testWidgets('a router with the same redirect opens Today on a fresh '
        'install and the picker for a half-done one', (tester) async {
      Future<void> pumpRouter(Map<String, Object> prefs) async {
        SharedPreferences.setMockInitialValues(prefs);
        FirstRun.debugReset();
        final router = GoRouter(
          initialLocation: Routes.today,
          redirect: (context, state) async {
            if (state.uri.path != Routes.today) return null;
            return FirstRun.redirect(await SharedPreferences.getInstance());
          },
          routes: [
            for (final (path, label) in [
              (Routes.today, 'TODAY'),
              (Routes.onboarding, 'WELCOME'),
              (Routes.interests, 'INTERESTS'),
              (Routes.notificationsOnboarding, 'PRIMER'),
            ])
              GoRoute(
                path: path,
                builder: (_, _) => Scaffold(body: Text(label)),
              ),
          ],
        );
        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await tester.pumpAndSettle();
      }

      await pumpRouter({});
      expect(find.text('TODAY'), findsOneWidget);

      await pumpRouter({kInstallCohortKey: 'new', kOnboardingShownKey: true});
      expect(find.text('INTERESTS'), findsOneWidget);

      await pumpRouter(_completedOnboarding);
      expect(find.text('TODAY'), findsOneWidget);
    });
  });

  group('setup cards', () {
    test('nothing before the user has engaged', () async {
      final (cards, _) = await _cards();
      expect(cards.day, 1);
      expect(cards.visibleCard, isNull);
      await _read(cards, FirstRunCards.readsToEngage - 1);
      expect(cards.visibleCard, isNull);
    });

    test('after a few lines: notifications, then interests', () async {
      final (cards, _) = await _cards();
      await _read(cards, FirstRunCards.readsToEngage);
      expect(cards.visibleCard, OnboardingCard.notifications);

      // The primer was seen (either answer): its card is done.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(kHasSeenNotificationPrompt, true);
      expect(cards.visibleCard, OnboardingCard.interests);

      await prefs.setBool(kHasSelectedInterestsKey, true);
      // The widget waits for the second day.
      expect(cards.visibleCard, isNull);
    });

    test('a save counts as engaged straight away', () async {
      final (cards, _) = await _cards();
      await cards.onEvent('favorite_toggled', {
        'kind': 'quote',
        'saved': 'true',
      });
      expect(cards.visibleCard, OnboardingCard.notifications);
    });

    test('"Not now" waits for a later day; close is for good', () async {
      final (cards, clock) = await _cards();
      final events = _record();
      await _read(cards, FirstRunCards.readsToEngage);

      await cards.later(OnboardingCard.notifications);
      expect(cards.visibleCard, OnboardingCard.interests);
      await cards.dismiss(OnboardingCard.interests);
      expect(cards.visibleCard, isNull);

      clock.nextDay();
      expect(cards.day, 2);
      expect(cards.visibleCard, OnboardingCard.notifications);
      await cards.dismiss(OnboardingCard.notifications);
      // Day 2: the widget's turn.
      expect(cards.visibleCard, OnboardingCard.widget);

      await pumpEventQueue();
      final actions = [
        for (final e in events)
          if (e.name == 'onboarding_card_action')
            '${e.params['card']}:${e.params['action']}',
      ];
      expect(actions, [
        'notifications:later',
        'interests:dismiss',
        'notifications:dismiss',
      ]);
    });

    test('state survives a restart; engagement is per run', () async {
      final (cards, clock) = await _cards();
      await _read(cards, FirstRunCards.readsToEngage);
      await cards.dismiss(OnboardingCard.notifications);
      clock.nextDay();

      final again = FirstRunCards(
        clock: () => clock.now,
        widgetsSupported: true,
      );
      await again.attach(
        await SharedPreferences.getInstance(),
        events: const Stream.empty(),
      );
      expect(again.day, 2);
      expect(again.visibleCard, isNull);
      await _read(again, FirstRunCards.readsToEngage);
      expect(again.visibleCard, OnboardingCard.interests);
    });

    test('no widget card where there are no widgets', () async {
      final (cards, clock) = await _cards(
        widgets: false,
        prefs: {
          kHasSeenNotificationPrompt: true,
          kHasSelectedInterestsKey: true,
        },
      );
      clock.nextDay();
      await _read(cards, FirstRunCards.readsToEngage);
      expect(cards.visibleCard, isNull);
    });

    test('legacy installs never get a card', () async {
      SharedPreferences.setMockInitialValues({kFirstRunFlowKey: 'legacy'});
      final cards = FirstRunCards(widgetsSupported: true);
      await cards.attach(
        await SharedPreferences.getInstance(),
        events: const Stream.empty(),
      );
      await _read(cards, 10);
      await cards.onEvent('favorite_toggled', {'saved': 'true'});
      expect(cards.visibleCard, isNull);
      final events = _record();
      await cards.logDay0();
      await pumpEventQueue();
      expect(events.where((e) => e.name == 'day0_actions'), isEmpty);
    });

    test('shown is logged once per card per run', () async {
      final (cards, _) = await _cards();
      final events = _record();
      cards.markShown(OnboardingCard.notifications);
      cards.markShown(OnboardingCard.notifications);
      await pumpEventQueue();
      final shown = events.where((e) => e.name == 'onboarding_card_shown');
      expect(shown, hasLength(1));
      expect(shown.single.params, {'card': 'notifications', 'day': 1});
    });
  });

  group('day0_actions', () {
    test('counts the install day and logs it on background', () async {
      final (cards, clock) = await _cards();
      final events = _record();
      await cards.onEvent('favorite_toggled', {'saved': 'true'});
      await cards.onEvent('favorite_toggled', {'saved': 'false'});
      await cards.onEvent('content_shared', {'kind': 'quote'});
      await cards.onEvent('item_viewed', {'kind': 'scene'});
      await cards.onEvent('item_viewed', {'kind': 'quote'});
      await cards.onEvent('facts_game_answered', const {});
      await cards.onEvent('facts_game_answered', const {});

      await cards.logDay0();
      await pumpEventQueue();
      final logged = events.where((e) => e.name == 'day0_actions').toList();
      expect(logged.single.params, {
        'saves': 1,
        'shares': 1,
        'scenes_viewed': 1,
        'facts_answered': 2,
        'items_viewed': 2,
        'total': 5,
        'session': 1,
      });

      // A later session the same day: running totals, numbered.
      await cards.onEvent('favorite_toggled', {'saved': 'true'});
      await cards.logDay0();
      await pumpEventQueue();
      final second = events.where((e) => e.name == 'day0_actions').last;
      expect(second.params['saves'], 2);
      expect(second.params['session'], 2);

      // Day 2: not counted, not logged.
      clock.nextDay();
      await cards.onEvent('favorite_toggled', {'saved': 'true'});
      await cards.logDay0();
      await pumpEventQueue();
      expect(events.where((e) => e.name == 'day0_actions'), hasLength(2));
      expect(cards.day0.saves, 2);
    });
  });

  group('first content', () {
    test('first_content_shown is logged once per install', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final events = _record();
      await FirstContent.log(ContentSource.seed, 840, prefs: prefs);
      await FirstContent.log(ContentSource.network, 120, prefs: prefs);
      await pumpEventQueue();
      final logged = events.where((e) => e.name == 'first_content_shown');
      expect(logged.single.params, {'ms_since_launch': 840, 'source': 'seed'});
    });

    test('offline with an empty database: a bundled quote', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final a = await FirstQuote.pick(
        DateTime(2026, 11, 24, 8),
        local: () async => const [],
      );
      final b = await FirstQuote.pick(
        DateTime(2026, 11, 24, 23),
        local: () async => const [],
      );
      expect(a.source, ContentSource.seed);
      expect(a.quote.content, isNotEmpty);
      expect(a.quote.author, isNotEmpty);
      // The same line all day.
      expect(b.quote.content, a.quote.content);
      final bundled = await FirstQuote.bundled();
      expect(bundled.length, greaterThanOrEqualTo(20));
    });

    test('local database quotes come first', () async {
      final d = DateTime.utc(2026);
      QuoteDto q(String id, String text) => QuoteDto(
        id: id,
        author: 'Someone',
        content: text,
        tags: const [],
        authorSlug: 'someone',
        length: text.length,
        dateAdded: d,
        dateModified: d,
      );
      final pick = await FirstQuote.pick(
        DateTime(2026, 11, 24),
        local: () async => [q('1', 'A short line.'), q('2', 'x' * 400)],
      );
      expect(pick.source, ContentSource.cache);
      // Too long for a first line.
      expect(pick.quote.id, '1');
    });
  });

  group('widget introduction', () {
    test('content-first installs get the card instead of the sheet', () async {
      SharedPreferences.setMockInitialValues({
        kFirstRunFlowKey: 'content_first',
        kOnboardingShownKey: true,
        kHasSelectedInterestsKey: true,
        kHasSeenNotificationPrompt: true,
        kAppOpenCountKey: 5,
      });
      final prefs = await SharedPreferences.getInstance();
      expect(QuoteWidgetIntro.shouldShow(prefs), isFalse);
      await prefs.setString(kFirstRunFlowKey, 'legacy');
      expect(QuoteWidgetIntro.shouldShow(prefs), isTrue);
    });
  });

  group('card slot', () {
    Widget app(FirstRunCards cards, List<OnboardingCard> opened) => MaterialApp(
      theme: buildQuotelyTheme(Brightness.light, const AppearanceSettings()),
      home: Scaffold(
        body: Column(
          children: [
            OnboardingCardSlot(
              cards: cards,
              starter: StarterPath(),
              onOpen: (c) async => opened.add(c),
            ),
          ],
        ),
      ),
    );

    testWidgets('one card at a time, each opening its page', (tester) async {
      late FirstRunCards cards;
      await tester.runAsync(() async {
        (cards, _) = await _cards();
        await _read(cards, FirstRunCards.readsToEngage);
      });
      final opened = <OnboardingCard>[];
      await tester.pumpWidget(app(cards, opened));
      await tester.pumpAndSettle();

      expect(find.text('A line a day, right on time.'), findsOneWidget);
      await tester.tap(find.text('Choose notifications'));
      await tester.pumpAndSettle();
      expect(opened, [OnboardingCard.notifications]);

      // The primer wasn't answered: "Not now" moves on to interests.
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.text('What should we talk about?'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Dismiss'));
      await tester.pumpAndSettle();
      expect(find.text('What should we talk about?'), findsNothing);
      expect(find.text('Choose notifications'), findsNothing);
    });

    testWidgets('legacy installs see only the starter path card', (
      tester,
    ) async {
      late FirstRunCards cards;
      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({kFirstRunFlowKey: 'legacy'});
        cards = FirstRunCards(widgetsSupported: true);
        await cards.attach(
          await SharedPreferences.getInstance(),
          events: const Stream.empty(),
        );
        await _read(cards, 10);
      });
      await tester.pumpWidget(app(cards, []));
      await tester.pumpAndSettle();
      expect(find.text('GETTING STARTED'), findsNothing);
      expect(find.text('Choose notifications'), findsNothing);
    });
  });

  group('pages opened from a card', () {
    Widget app(String page, List<String> log) {
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => Scaffold(
              body: Column(
                children: [
                  const Text('TODAY'),
                  TextButton(
                    onPressed: () async {
                      await context.push(page, extra: true);
                      log.add('back');
                    },
                    child: const Text('open'),
                  ),
                ],
              ),
            ),
          ),
          GoRoute(
            path: Routes.notificationsOnboarding,
            builder: (_, s) =>
                NotificationsOnboardingScreen(standalone: s.extra == true),
          ),
          GoRoute(
            path: Routes.widgetOnboarding,
            builder: (_, s) => WidgetOnboardingScreen(
              standalone: s.extra == true,
              onAdd: (_, _) async {},
            ),
          ),
        ],
      );
      return ProviderScope(
        overrides: [
          fetchTodayQuoteOfTheDayProvider.overrideWith(
            (ref) => Future.error('offline'),
          ),
          sceneOfTheDayProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp.router(
          theme: buildQuotelyTheme(
            Brightness.light,
            const AppearanceSettings(),
          ),
          routerConfig: router,
        ),
      );
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    for (final page in [
      Routes.notificationsOnboarding,
      Routes.widgetOnboarding,
    ]) {
      testWidgets('$page: no step count, and back to Today', (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({
          kFirstRunFlowKey: 'content_first',
          kInstallCohortKey: 'new',
          kOnboardingShownKey: true,
        });
        final log = <String>[];
        await tester.pumpWidget(app(page, log));
        await settle(tester);
        await tester.tap(find.text('open'));
        await settle(tester);
        expect(find.textContaining('Step '), findsNothing);

        await tester.tap(find.text('Not now'));
        await settle(tester);
        expect(find.text('TODAY'), findsOneWidget);
        expect(log, ['back']);

        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getBool(
            page == Routes.widgetOnboarding
                ? kQuoteWidgetIntroShownKey
                : kHasSeenNotificationPrompt,
          ),
          isTrue,
        );
      });
    }
  });
}
