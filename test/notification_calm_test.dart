import 'package:flutter_test/flutter_test.dart';
import 'package:quotely_flutter_app/constants/notification_keys.dart';
import 'package:quotely_flutter_app/constants/notification_types.dart';
import 'package:quotely_flutter_app/constants/series.dart';
import 'package:quotely_flutter_app/constants/shared_preference_keys.dart';
import 'package:quotely_flutter_app/services/notification_policy.dart';
import 'package:quotely_flutter_app/services/notification_service.dart';
import 'package:quotely_flutter_app/services/notification_trim.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records topic calls and the device schedule instead of FCM and the
/// notifications plugin.
class _Fake {
  _Fake({this.localWorks = true});

  final bool localWorks;
  final subscribed = <String>[];
  final unsubscribed = <String>[];
  final local = <bool>[];

  NotificationService get service => NotificationService(
    subscribe: (t) async => subscribed.add(t),
    unsubscribe: (t) async => unsubscribed.add(t),
    dailyQuote: (on) async {
      local.add(on);
      return on && localWorks;
    },
  );
}

Future<SharedPreferences> _prefs(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

/// What an older version seeded on first launch: every kind it knew stored
/// as on. The kinds added later (Friday lines, followed titles and people)
/// were never stored.
Map<String, Object> _seededLegacy([Map<String, Object> extra = const {}]) => {
  kNotificationDefaultsKey: 'legacy',
  kInstallCohortKey: 'existing',
  kOnboardingShownKey: true,
  kNotificationsInitializedKey: true,
  kNotificationEnabled: true,
  kNotificationQuoteOfTheDay: true,
  kNotificationDailyInspiration: true,
  kNotificationMotivation: true,
  kNotificationFactOfTheDay: true,
  kNotificationDailyBrainFood: true,
  kNotificationWeirdFactWednesday: true,
  ...extra,
};

Set<String> _on(SharedPreferences prefs) => {
  for (final t in kNotificationTypes)
    if (NotificationService.isEnabled(prefs, t.prefKey)) t.prefKey,
};

void main() {
  group('daily quote time', () {
    test('defaults to 8:00 and reads the stored choice', () async {
      expect(DailyQuoteTime.minutes(await _prefs({})), 8 * 60);
      expect(
        DailyQuoteTime.minutes(await _prefs({kDailyQuoteMinutesKey: 390})),
        390,
      );
    });

    test('a time inside quiet hours moves to the end of the window', () {
      int eff(int m, {bool on = true, int s = 22 * 60, int e = 7 * 60}) =>
          DailyQuoteTime.effectiveMinutes(
            m,
            quietEnabled: on,
            quietStart: s,
            quietEnd: e,
          );
      expect(eff(8 * 60), 8 * 60);
      expect(eff(6 * 60 + 30), 7 * 60);
      expect(eff(23 * 60), 7 * 60);
      expect(eff(7 * 60), 7 * 60, reason: 'the end is outside the window');
      expect(eff(6 * 60, on: false), 6 * 60);
      // A window that doesn't wrap midnight.
      expect(eff(13 * 60, s: 12 * 60, e: 14 * 60), 14 * 60);
      expect(eff(9 * 60, s: 12 * 60, e: 14 * 60), 9 * 60);
    });

    test('before the time: today first, one per day', () {
      final times = DailyQuoteTime.nextFireTimes(
        DateTime(2026, 11, 24, 6, 15),
        8 * 60,
        count: 3,
      );
      expect(times, [
        DateTime(2026, 11, 24, 8),
        DateTime(2026, 11, 25, 8),
        DateTime(2026, 11, 26, 8),
      ]);
    });

    test('at or after the time: tomorrow first, across month and year', () {
      expect(
        DailyQuoteTime.nextFireTimes(
          DateTime(2026, 12, 31, 8),
          8 * 60,
          count: 2,
        ),
        [DateTime(2027, 1, 1, 8), DateTime(2027, 1, 2, 8)],
      );
      expect(
        DailyQuoteTime.nextFireTimes(
          DateTime(2026, 2, 28, 21, 30),
          7 * 60 + 45,
          count: 1,
        ),
        [DateTime(2026, 3, 1, 7, 45)],
      );
    });

    test('fourteen days by default, all on the same wall-clock time', () {
      final times = DailyQuoteTime.nextFireTimes(
        DateTime(2026, 3, 20, 12),
        8 * 60 + 30,
      );
      expect(times, hasLength(14));
      for (final t in times) {
        expect((t.hour, t.minute), (8, 30));
      }
    });
  });

  group('Quote of the day goes local', () {
    test(
      'subscribing schedules it on the device and leaves the FCM topic',
      () async {
        await _prefs({});
        final fake = _Fake();
        await fake.service.subscribeToTopic(kNotificationQuoteOfTheDayTopic);
        expect(fake.local, [true]);
        expect(fake.subscribed, isEmpty);
        expect(fake.unsubscribed, [kNotificationQuoteOfTheDayTopic]);
      },
    );

    test(
      'when it cannot be scheduled, the FCM topic is the fallback',
      () async {
        await _prefs({});
        final fake = _Fake(localWorks: false);
        await fake.service.subscribeToTopic(kNotificationQuoteOfTheDayTopic);
        expect(fake.subscribed, [kNotificationQuoteOfTheDayTopic]);
      },
    );

    test('unsubscribing cancels the schedule too', () async {
      await _prefs({});
      final fake = _Fake();
      await fake.service.unsubscribeFromTopic(kNotificationQuoteOfTheDayTopic);
      expect(fake.local, [false]);
      expect(fake.unsubscribed, [kNotificationQuoteOfTheDayTopic]);
    });

    test('other topics are untouched', () async {
      await _prefs({});
      final fake = _Fake();
      await fake.service.subscribeToTopic(kNotificationFactOfTheDayTopic);
      expect(fake.local, isEmpty);
      expect(fake.subscribed, [kNotificationFactOfTheDayTopic]);
    });

    test('a new install schedules the daily quote and joins no FCM '
        'topic but the weekly series (it follows nobody yet)', () async {
      SharedPreferences.setMockInitialValues({});
      await NotificationService.resolveDefaults();
      final fake = _Fake();
      await fake.service.initializeNotificationPreferencesOnce();
      expect(fake.subscribed.toSet(), {for (final s in kSeries) s.topic});
      expect(fake.local, everyElement(isTrue));
      expect(fake.local, isNotEmpty);
    });

    test('syncDailyQuote follows the prefs and the master switch', () async {
      await _prefs({kNotificationQuoteOfTheDay: true});
      var fake = _Fake();
      await fake.service.syncDailyQuote();
      expect(fake.local, [true]);

      await _prefs({
        kNotificationQuoteOfTheDay: true,
        kNotificationEnabled: false,
      });
      fake = _Fake();
      await fake.service.syncDailyQuote();
      expect(fake.local, [false]);
    });
  });

  group('calm migration', () {
    test(
      'a seeded, untouched older install moves to the calm defaults',
      () async {
        final prefs = await _prefs(_seededLegacy());
        final fake = _Fake();
        final changes = await CalmMigration.run(prefs, fake.service);

        expect(_on(prefs), NotificationService.calmDefaultOn);
        expect(changes.values.where((on) => !on), hasLength(6));
        expect(
          fake.unsubscribed,
          containsAll(<String>[
            kNotificationDailyInspirationTopic,
            kNotificationMotivationMondayTopic,
            kNotificationFactOfTheDayTopic,
            kNotificationDailyBrainFoodTopic,
            kNotificationWeirdFactWednesdayTopic,
            kNotificationFridayNightLinesTopic,
          ]),
        );
        expect(prefs.getBool(kCalmMigrationDoneKey), isTrue);
        expect(CalmMigration.showNote(prefs), isTrue);
        // The "Too many notifications?" sheet isn't offered on top.
        expect(NotificationTrim.shouldOffer(prefs), isFalse);
      },
    );

    test('an explicit choice keeps every stored value; only unset kinds '
        'take the calm default', () async {
      final prefs = await _prefs(
        _seededLegacy({kNotificationDailyInspiration: false}),
      );
      final changes = await CalmMigration.run(prefs, _Fake().service);

      // Unset: Friday lines goes off; followed people and titles stay on.
      expect(changes, {kNotificationFridayNightLines: false});
      expect(prefs.getBool(kNotificationFactOfTheDay), isTrue);
      expect(prefs.getBool(kNotificationDailyBrainFood), isTrue);
      expect(prefs.getBool(kNotificationDailyInspiration), isFalse);
      expect(CalmMigration.showNote(prefs), isTrue);
    });

    test('an answered trim sheet counts as a choice', () async {
      final prefs = await _prefs(
        _seededLegacy({
          kNotificationTrimShownKey: true,
          kNotificationFridayNightLines: true,
          kNotificationFollowedTitles: true,
          kNotificationFollowedPeople: true,
        }),
      );
      expect(CalmMigration.plan(prefs), isEmpty);
    });

    test('a calm install and an all-off install are left alone', () async {
      expect(
        CalmMigration.plan(
          await _prefs({
            kNotificationDefaultsKey: 'calm',
            kNotificationDailyInspiration: true,
          }),
        ),
        isEmpty,
      );
      expect(
        CalmMigration.plan(
          await _prefs(_seededLegacy({kNotificationEnabled: false})),
        ),
        isEmpty,
      );
    });

    test('runs once', () async {
      final prefs = await _prefs(_seededLegacy());
      await CalmMigration.run(prefs, _Fake().service);
      await prefs.setBool(kNotificationFactOfTheDay, true);
      final fake = _Fake();
      expect(await CalmMigration.run(prefs, fake.service), isEmpty);
      expect(fake.unsubscribed, isEmpty);
      expect(prefs.getBool(kNotificationFactOfTheDay), isTrue);
    });

    test('nothing to change: no note', () async {
      final prefs = await _prefs({
        kNotificationDefaultsKey: 'legacy',
        kNotificationEnabled: true,
        for (final t in kNotificationTypes)
          t.prefKey: NotificationService.calmDefaultOn.contains(t.prefKey),
      });
      expect(await CalmMigration.run(prefs, _Fake().service), isEmpty);
      expect(CalmMigration.showNote(prefs), isFalse);
      expect(CalmMigration.isDone(prefs), isTrue);
    });
  });

  group('ignored-push backoff', () {
    final now = DateTime(2026, 11, 24, 12);

    Future<SharedPreferences> full({DateTime? lastOpen}) => _prefs({
      kNotificationDefaultsKey: 'legacy',
      kNotificationEnabled: true,
      for (final t in kNotificationTypes) t.prefKey: true,
      if (lastOpen != null) kLastAppOpenKey: lastOpen.toIso8601String(),
    });

    test('seven ignored pushes and three days away trigger it', () async {
      final prefs = await full(lastOpen: now.subtract(const Duration(days: 3)));
      for (var i = 1; i < PushBackoff.threshold; i++) {
        expect(await PushBackoff.recordIgnored(prefs, now: now), isFalse);
      }
      expect(await PushBackoff.recordIgnored(prefs, now: now), isTrue);
    });

    test(
      'not while the app was opened recently, however many pushes',
      () async {
        final prefs = await full(
          lastOpen: now.subtract(const Duration(days: 1)),
        );
        for (var i = 0; i < 20; i++) {
          expect(await PushBackoff.recordIgnored(prefs, now: now), isFalse);
        }
      },
    );

    test('opening the app resets the count', () async {
      final prefs = await full(lastOpen: now.subtract(const Duration(days: 5)));
      for (var i = 0; i < 6; i++) {
        await PushBackoff.recordIgnored(prefs, now: now);
      }
      await PushBackoff.recordOpen(prefs, now: now);
      expect(PushBackoff.ignoredCount(prefs), 0);
      expect(await PushBackoff.recordIgnored(prefs, now: now), isFalse);
    });

    test('nothing to cut: someone on the daily quote alone', () async {
      final prefs = await _prefs({
        kNotificationEnabled: true,
        for (final t in kNotificationTypes)
          t.prefKey: t.prefKey == kNotificationQuoteOfTheDay,
        kPushIgnoredCountKey: 50,
      });
      expect(PushBackoff.shouldApply(prefs, now: now), isFalse);
    });

    test('apply keeps only Quote of the day, remembers the rest, and '
        'restore brings them back', () async {
      final prefs = await full();
      await prefs.setString(kFollowedTitleSlugsKey, '{"1":"the-godfather"}');
      final fake = _Fake();
      final paused = await PushBackoff.apply(prefs, fake.service);

      expect(_on(prefs), {kNotificationQuoteOfTheDay});
      expect(paused, hasLength(kNotificationTypes.length - 1));
      expect(PushBackoff.isApplied(prefs), isTrue);
      expect(NotifProfile.of(prefs), NotifProfile.backoff);
      expect(
        fake.unsubscribed,
        contains('${kNotificationTitleTopicPrefix}the-godfather'),
      );
      expect(
        fake.unsubscribed,
        isNot(contains(kNotificationQuoteOfTheDayTopic)),
      );
      // Only once.
      await prefs.setInt(kPushIgnoredCountKey, 99);
      expect(PushBackoff.shouldApply(prefs), isFalse);

      final restoreFake = _Fake();
      await PushBackoff.restore(prefs, restoreFake.service);
      expect(_on(prefs), {for (final t in kNotificationTypes) t.prefKey});
      expect(PushBackoff.isApplied(prefs), isFalse);
      expect(restoreFake.subscribed, contains(kNotificationFactOfTheDayTopic));
    });
  });

  test('notif_profile', () async {
    expect(
      NotifProfile.of(await _prefs({kNotificationDefaultsKey: 'calm'})),
      NotifProfile.calm,
    );
    expect(NotifProfile.of(await _prefs(_seededLegacy())), NotifProfile.full);
    expect(
      NotifProfile.of(await _prefs({kNotificationEnabled: false})),
      NotifProfile.off,
    );
  });

  test('notification kinds', () {
    expect(NotificationKind.of(from: '/topics/quote-of-the-day'), 'qotd_push');
    expect(
      NotificationKind.of(from: '/topics/author_maya-angelou'),
      'followed_author',
    );
    expect(
      NotificationKind.of(from: '/topics/title_the-godfather'),
      'followed_title',
    );
    expect(
      NotificationKind.of(from: '/topics/friday_night_lines'),
      'weekly_friday_lines',
    );
    expect(NotificationKind.of(data: {'kind': 'qotd_local'}), 'qotd_local');
    expect(
      NotificationKind.of(data: {'routeName': '/fact-of-the-day'}),
      'fact',
    );
    expect(
      NotificationKind.of(data: {'routeName': '/author-detail/x'}),
      'followed_author',
    );
    expect(NotificationKind.of(), 'other');
  });
}
