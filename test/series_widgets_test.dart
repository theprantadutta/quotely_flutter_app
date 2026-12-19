import 'dart:async';

import 'package:drift/native.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quotely_flutter_app/components/series/series_past_list.dart';
import 'package:quotely_flutter_app/components/series/series_today_card.dart';
import 'package:quotely_flutter_app/components/thread/thread.dart';
import 'package:quotely_flutter_app/constants/series.dart';
import 'package:quotely_flutter_app/constants/shared_preference_keys.dart';
import 'package:quotely_flutter_app/database/database.dart';
import 'package:quotely_flutter_app/dtos/series_entry_dto.dart';
import 'package:quotely_flutter_app/riverpods/series_providers.dart';
import 'package:quotely_flutter_app/screens/series_entry_screen.dart';
import 'package:quotely_flutter_app/service_locator/init_service_locators.dart';
import 'package:quotely_flutter_app/services/notification_service.dart';
import 'package:quotely_flutter_app/services/series_events.dart';
import 'package:quotely_flutter_app/services/series_service.dart';
import 'package:quotely_flutter_app/state_providers/scene_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'series_fixtures.dart';

class _FakeAnalytics implements FirebaseAnalytics {
  final events = <(String, Map<String, Object>?)>[];

  @override
  Future<void> logEvent({
    required String name,
    Map<String, Object>? parameters,
    List<AnalyticsEventItem>? items,
    AnalyticsCallOptions? callOptions,
  }) async => events.add((name, parameters));

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

late _FakeAnalytics _analytics;

const _entryRoute = Key('entry-route');
const _pastRoute = Key('past-route');
const _authorRoute = Key('author-route');

/// [home] at `/` with the series and author routes stubbed, under the real
/// theme, at [textScale] on a [size] screen.
Widget _app(
  Widget home, {
  List overrides = const [],
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) => ProviderScope(
  overrides: [...overrides],
  child: MaterialApp.router(
    theme: buildQuotelyTheme(brightness, const AppearanceSettings()),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    routerConfig: GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => home),
        GoRoute(
          path: '/series/:key/past',
          builder: (_, _) => const Scaffold(body: SizedBox(key: _pastRoute)),
        ),
        GoRoute(
          path: '/series/:key',
          builder: (_, _) => const Scaffold(body: SizedBox(key: _entryRoute)),
        ),
        GoRoute(
          path: '/author-detail/:slug',
          builder: (_, _) => const Scaffold(body: SizedBox(key: _authorRoute)),
        ),
      ],
    ),
  ),
);

/// A few frames: enough for loads, without waiting on endless shimmer.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Unmounts and lets pending timers (backdrop, router) run out.
Future<void> _teardown(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 5));
}

void _screen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

SeriesEntry _entry({int? today = 3, String? imageUrl, String? name}) =>
    SeriesEntry.fromJson(
      entryJson(
        today: today,
        imageUrl: imageUrl,
        name: name ?? 'Vincent van Gogh',
      ),
    );

Iterable<String> _logged(String name) =>
    _analytics.events.where((e) => e.$1 == name).map((e) => e.$1);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      kAcceptedLegalVersionKey: kCurrentLegalVersion,
      kNotificationDefaultsKey: 'calm',
    });
    _analytics = _FakeAnalytics();
    SeriesEvents.resetForTest();
    getIt.registerSingleton<FirebaseAnalytics>(_analytics);
    getIt.registerSingleton<AppDatabase>(
      AppDatabase.forTesting(NativeDatabase.memory()),
    );
    FollowedAuthors.notifications = () =>
        NotificationService(subscribe: (_) async {}, unsubscribe: (_) async {});
  });

  tearDown(() async {
    FollowedAuthors.notifications = NotificationService.new;
    await getIt.reset(dispose: false);
  });

  group('Today card', () {
    test('story on Monday; after that until it is read, then the quote', () {
      bool? story(int? day, {bool read = false, List<int>? days}) =>
          seriesTodayShowsStory(
            SeriesEntry.fromJson(
              entryJson(today: day, days: days ?? [0, 1, 2, 3]),
            ),
            storyRead: read,
          );
      expect(story(0), isTrue);
      expect(story(0, read: true), isTrue);
      expect(story(3), isTrue);
      expect(story(3, read: true), isFalse);
      expect(story(null, read: true), isTrue);
      // No quotes at all: the story is all there is.
      expect(story(3, read: true, days: []), isTrue);
      expect(seriesTodayShowsStory(null, storyRead: true), isNull);
      expect(
        seriesTodayShowsStory(
          SeriesEntry.fromJson(entryJson(isLive: false)),
          storyRead: false,
        ),
        isNull,
      );
    });

    testWidgets('story card: who, then and now, and Read their story', (
      tester,
    ) async {
      _screen(tester, const Size(390, 844));
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: SeriesTodayCard.story(
              series: kUnsungLegends,
              entry: _entry(today: 0),
            ),
          ),
        ),
      );
      await _settle(tester);

      expect(find.text('UNSUNG LEGENDS'), findsOneWidget);
      expect(find.text('Vincent van Gogh'), findsOneWidget);
      expect(find.text('PAINTING · 1853 – 1890'), findsOneWidget);
      expect(find.textContaining('He sold one painting'), findsOneWidget);
      expect(find.text('Sold one painting in his lifetime'), findsOneWidget);
      expect(find.text('Read their story'), findsOneWidget);
      expect(_logged('series_card_shown'), hasLength(1));

      await tester.tap(find.text('Read their story'));
      await _settle(tester);
      expect(find.byKey(_entryRoute), findsOneWidget);
      expect(_logged('series_card_opened'), hasLength(1));
    });

    testWidgets('Legends leaves both swipe directions to Today', (
      tester,
    ) async {
      _screen(tester, const Size(360, 780));
      final entry = _entry(today: 0);
      final pager = PageController(initialPage: 1);
      addTearDown(pager.dispose);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: Center(
              child: SizedBox(
                height: 520,
                child: PageView(
                  controller: pager,
                  scrollDirection: Axis.vertical,
                  children: [
                    const Text('Before'),
                    SeriesTodayCard.story(series: kUnsungLegends, entry: entry),
                    const Text('After'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await _settle(tester);
      expect(
        find.descendant(
          of: find.byType(SeriesTodayCard),
          matching: find.byType(SingleChildScrollView),
        ),
        findsNothing,
      );
      expect(find.text('NOW'), findsOneWidget);
      expect(find.text(entry.nowLine).hitTestable(), findsOneWidget);
      expect(find.text('Read their story').hitTestable(), findsOneWidget);
      await tester.drag(find.text(entry.nowLine), const Offset(0, -340));
      await tester.pumpAndSettle();
      expect(pager.page, 2);
      pager.jumpToPage(1);
      await tester.pumpAndSettle();
      await tester.drag(find.text(entry.thenLine), const Offset(0, 340));
      await tester.pumpAndSettle();
      expect(pager.page, 0);
    });

    testWidgets('quote card: the day quote under This week’s legend', (
      tester,
    ) async {
      _screen(tester, const Size(390, 844));
      final entry = _entry(today: 3);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: SeriesTodayCard.quote(
              series: kUnsungLegends,
              entry: entry,
              message: ThreadMessage.fromQuote(entry.todayQuote!.quote),
            ),
          ),
        ),
      );
      await _settle(tester);

      expect(find.text('THIS WEEK’S LEGEND'), findsOneWidget);
      expect(find.textContaining('(q3)'), findsOneWidget);
      await tester.tap(find.textContaining('(q3)'));
      await _settle(tester);
      expect(find.byKey(_entryRoute), findsOneWidget);
    });

    for (final (label, size, scale) in [
      ('a short phone at 2x text', const Size(320, 568), 2.0),
      ('a phone at 3.1x text', const Size(390, 844), 3.1),
      ('an iPad landscape at 1.5x text', const Size(1366, 1024), 1.5),
    ]) {
      testWidgets('story card never overflows on $label', (tester) async {
        _screen(tester, size);
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: SeriesTodayCard.story(
                series: kUnsungLegends,
                entry: _entry(
                  today: 0,
                  name: 'Johann Wolfgang von Goethe the Younger',
                ),
              ),
            ),
            textScale: scale,
          ),
        );
        await _settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Read their story'), findsOneWidget);
      });
    }
  });

  group('Entry screen', () {
    Widget screen(
      SeriesEntry? entry, {
      double textScale = 1,
      Brightness brightness = Brightness.light,
      Future<SeriesEntry?> Function()? load,
    }) => _app(
      const SeriesEntryScreen(seriesKey: kUnsungLegendsKey, source: 'push'),
      textScale: textScale,
      brightness: brightness,
      overrides: [
        currentSeriesEntryProvider(
          kUnsungLegendsKey,
        ).overrideWith((ref) => load?.call() ?? Future.value(entry)),
      ],
    );

    testWidgets('header, story, quotes so far, links, and logs the view', (
      tester,
    ) async {
      _screen(tester, const Size(390, 3000));
      await tester.pumpWidget(screen(_entry(today: 3)));
      await _settle(tester);

      expect(find.text('Vincent van Gogh'), findsOneWidget);
      expect(find.text('THIS WEEK’S LEGEND'), findsOneWidget);
      expect(find.text('PAINTING · 1853 – 1890'), findsOneWidget);
      expect(find.textContaining('He sold one painting'), findsOneWidget);
      expect(
        find.textContaining('painted for barely a decade'),
        findsOneWidget,
      );
      expect(find.text('Source: Wikipedia'), findsOneWidget);
      expect(find.text('More from Vincent van Gogh'), findsOneWidget);
      expect(find.bySemanticsLabel('Follow Vincent van Gogh'), findsOneWidget);
      // Monday to Thursday so far; today's is marked.
      for (final d in [0, 1, 2, 3]) {
        expect(find.textContaining('(q$d)'), findsOneWidget, reason: 'day $d');
      }
      expect(find.textContaining('(q4)'), findsNothing);
      expect(find.text('TODAY · THU 10 DEC'), findsOneWidget);
      expect(find.text('Past legends'), findsOneWidget);
      expect(find.text('Report a problem with this story'), findsOneWidget);

      expect(_logged('series_entry_viewed'), hasLength(1));
      final viewed = _analytics.events.firstWhere(
        (e) => e.$1 == 'series_entry_viewed',
      );
      expect(viewed.$2, containsPair('source', 'push'));
      expect(viewed.$2, containsPair('series', 'unsung-legends'));
      // The whole story fits this tall screen: counted as read.
      expect(_logged('series_story_read'), hasLength(1));

      // Opened: Today now shows the day's quote instead of the story.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SeriesEntryScreen)),
      );
      expect(container.read(seriesStoriesReadProvider), contains('ul-0001'));

      await tester.tap(find.text('Past legends'));
      await _settle(tester);
      expect(find.byKey(_pastRoute), findsOneWidget);
      await _teardown(tester);
    });

    testWidgets('Follow and More from', (tester) async {
      _screen(tester, const Size(390, 3000));
      await tester.pumpWidget(screen(_entry()));
      await _settle(tester);

      await tester.tap(find.bySemanticsLabel('Follow Vincent van Gogh'));
      await _settle(tester);
      expect(find.text('✓ Following'), findsOneWidget);

      await tester.tap(find.text('More from Vincent van Gogh'));
      await _settle(tester);
      expect(find.byKey(_authorRoute), findsOneWidget);
    });

    testWidgets('a subject without an author page has no Follow', (
      tester,
    ) async {
      _screen(tester, const Size(390, 3000));
      final json = entryJson();
      (json['subject'] as Map)['authorSlug'] = null;
      await tester.pumpWidget(screen(SeriesEntry.fromJson(json)));
      await _settle(tester);
      expect(find.text('Follow'), findsNothing);
      expect(find.textContaining('More from'), findsNothing);
    });

    for (final (label, size, scale, brightness) in [
      ('a short phone at 2x text', const Size(320, 568), 2.0, Brightness.light),
      (
        'a phone at 3.1x text, dark',
        const Size(390, 844),
        3.1,
        Brightness.dark,
      ),
      ('an iPad at 1.5x text', const Size(1024, 1366), 1.5, Brightness.light),
    ]) {
      testWidgets('never overflows on $label', (tester) async {
        _screen(tester, size);
        await tester.pumpWidget(
          screen(_entry(), textScale: scale, brightness: brightness),
        );
        await _settle(tester);
        expect(tester.takeException(), isNull);
        // Scrolls all the way to the Report button without trouble.
        await tester.scrollUntilVisible(
          find.text('Report a problem with this story'),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('loading skeleton fits a short screen at large text', (
      tester,
    ) async {
      _screen(tester, const Size(320, 480));
      await tester.pumpWidget(
        screen(
          null,
          textScale: 2,
          load: () => Completer<SeriesEntry?>().future,
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(DetailSkeleton), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('nothing live: a calm empty state with Past legends', (
      tester,
    ) async {
      _screen(tester, const Size(320, 568));
      await tester.pumpWidget(screen(null, textScale: 2));
      await _settle(tester);
      expect(find.text(kUnsungLegends.emptyMessage), findsOneWidget);
      expect(find.text('Past legends'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an error offers Retry', (tester) async {
      _screen(tester, const Size(390, 844));
      var calls = 0;
      await tester.pumpWidget(
        screen(
          null,
          load: () async {
            calls++;
            if (calls == 1) throw StateError('offline');
            return _entry();
          },
        ),
      );
      await _settle(tester);
      expect(find.text('Couldn’t load Unsung Legends.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await _settle(tester);
      expect(find.text('Vincent van Gogh'), findsOneWidget);
    });
  });

  group('Past list', () {
    testWidgets('pages through GetAll and opens an entry', (tester) async {
      _screen(tester, const Size(390, 844));
      final service = SeriesService(
        baseUrl: 'https://api.test',
        fetch: (url) async => throw UnimplementedError(url),
      );
      await tester.pumpWidget(
        _app(
          Scaffold(body: SeriesPastList(series: kUnsungLegends)),
          textScale: 2,
          overrides: [
            seriesServiceProvider.overrideWithValue(service),
            seriesPageProvider(kUnsungLegendsKey, 1, 10).overrideWith(
              (ref) async => SeriesPage(
                entries: [
                  SeriesEntry.fromJson(
                    entryJson(id: 'a', withQuotes: false, isLive: false),
                  ),
                  SeriesEntry.fromJson(
                    entryJson(
                      id: 'b',
                      withQuotes: false,
                      isLive: false,
                      name: 'Emily Dickinson',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Vincent van Gogh'), findsOneWidget);
      expect(find.text('Emily Dickinson'), findsOneWidget);
      expect(find.text('WEEK OF DEC 7, 2026'), findsNWidgets(2));
    });
  });
}
