import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/notification_keys.dart';
import '../constants/notification_types.dart';
import '../constants/series.dart';
import '../constants/shared_preference_keys.dart';
import 'app_analytics.dart';
import 'notification_service.dart';

/// The `kind` parameter every notification analytics event carries, so
/// opens, schedules and the backoff can be compared per kind.
abstract final class NotificationKind {
  static const qotdLocal = 'qotd_local';
  static const qotdPush = 'qotd_push';
  static const inspiration = 'inspiration';
  static const fact = 'fact';
  static const brainFood = 'brain_food';
  static const scene = 'scene';
  static const followedAuthor = 'followed_author';
  static const followedTitle = 'followed_title';
  static const weeklyMotivation = 'weekly_motivation_monday';
  static const weeklyWeirdFact = 'weekly_weird_fact';
  static const weeklyFridayLines = 'weekly_friday_lines';
  static const broadcast = 'broadcast';
  static const other = 'other';

  static const _byTopic = {
    kNotificationQuoteOfTheDayTopic: qotdPush,
    kNotificationDailyInspirationTopic: inspiration,
    kNotificationMotivationMondayTopic: weeklyMotivation,
    kNotificationFactOfTheDayTopic: fact,
    kNotificationDailyBrainFoodTopic: brainFood,
    kNotificationWeirdFactWednesdayTopic: weeklyWeirdFact,
    kNotificationFridayNightLinesTopic: weeklyFridayLines,
    kNotificationAllTopic: broadcast,
  };

  static const _byRoute = {
    '/quote-of-the-day': qotdPush,
    '/daily-inspiration': inspiration,
    '/motivation-monday': weeklyMotivation,
    '/fact-of-the-day': fact,
    '/daily-brain-food': brainFood,
    '/weird-fact-wednesday': weeklyWeirdFact,
    '/friday-night-lines': weeklyFridayLines,
  };

  /// The kind of a notification: the payload's own `kind` (newer backend
  /// sends and the app's local ones), else the FCM topic it came through
  /// ([from] is `/topics/<topic>`), else its route.
  static String of({String? from, Map<String, dynamic> data = const {}}) {
    final explicit = data['kind']?.toString();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    if (from != null && from.startsWith('/topics/')) {
      final topic = from.substring('/topics/'.length);
      if (topic.startsWith(kNotificationAuthorTopicPrefix)) {
        return followedAuthor;
      }
      if (topic.startsWith(kNotificationTitleTopicPrefix)) return followedTitle;
      final known = _byTopic[topic] ?? seriesByTopic(topic)?.notificationKind;
      if (known != null) return known;
    }
    final route = data['routeName']?.toString() ?? '';
    final known = _byRoute[route] ?? seriesByPushRoute(route)?.notificationKind;
    if (known != null) return known;
    if (route.startsWith('/author-detail/')) return followedAuthor;
    if (route.startsWith('/title/')) return followedTitle;
    if (route.startsWith('/scenes')) return scene;
    return other;
  }
}

/// The `notif_profile` user property: what this install receives.
enum NotifProfile {
  /// One quote a day, plus anything from people and titles followed.
  calm,

  /// More than that.
  full,

  /// [PushBackoff] cut it back to the daily quote.
  backoff,

  /// All notifications off.
  off;

  static NotifProfile of(SharedPreferences prefs) {
    if (!NotificationService.isEnabled(prefs, kNotificationEnabled)) {
      return off;
    }
    if (PushBackoff.isApplied(prefs)) return backoff;
    final extra = kNotificationTypes.any(
      (t) =>
          !NotificationService.calmDefaultOn.contains(t.prefKey) &&
          NotificationService.isEnabled(prefs, t.prefKey),
    );
    return extra ? full : calm;
  }

  /// Sets the user property from the current prefs. Never throws.
  static Future<void> report() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      setAppUserProperty('notif_profile', of(prefs).name);
    } catch (e) {
      debugPrint('notif_profile failed: $e');
    }
  }
}

/// When Quote of the day arrives: a local time of day, default 8:00.
abstract final class DailyQuoteTime {
  static const defaultMinutes = 8 * 60;

  /// The chosen time, minutes after midnight.
  static int minutes(SharedPreferences prefs) =>
      prefs.getInt(kDailyQuoteMinutesKey) ?? defaultMinutes;

  /// [minutes] moved out of quiet hours: a time inside the window becomes
  /// the end of the window, the first minute notifications may show.
  static int effectiveMinutes(
    int minutes, {
    required bool quietEnabled,
    required int quietStart,
    required int quietEnd,
  }) {
    if (!quietEnabled) return minutes;
    return NotificationService.inQuietWindow(minutes, quietStart, quietEnd)
        ? quietEnd
        : minutes;
  }

  /// The next [count] times, strictly after [now], at [minutes] past local
  /// midnight. Built from local calendar days, so a daylight-saving change
  /// keeps the wall-clock time.
  static List<DateTime> nextFireTimes(
    DateTime now,
    int minutes, {
    int count = 14,
  }) {
    final times = <DateTime>[];
    for (var day = 0; times.length < count && day <= count + 1; day++) {
      final at = DateTime(
        now.year,
        now.month,
        now.day + day,
        minutes ~/ 60,
        minutes % 60,
      );
      if (at.isAfter(now)) times.add(at);
    }
    return times;
  }
}

/// Once, on the first launch of the version that brings it: installs that
/// never touched their notification settings move to the calm defaults
/// ([NotificationService.calmDefaultOn]: the daily quote plus followed
/// people and titles). Every explicit choice is kept.
///
/// "Never touched" means, per kind, no stored value. On top of that, an
/// older install whose stored kinds are exactly what an older version
/// seeded (every kind on, the master switch on, the "Too many
/// notifications?" sheet never answered) counts as untouched as a whole:
/// those values were written for the user, not by them. Turning even one
/// kind off, or answering the sheet, makes every stored value a choice.
abstract final class CalmMigration {
  static bool isDone(SharedPreferences prefs) =>
      prefs.getBool(kCalmMigrationDoneKey) ?? false;

  /// What the migration would store: pref key → value. Empty when there is
  /// nothing to change.
  static Map<String, bool> plan(SharedPreferences prefs) {
    if (isDone(prefs)) return const {};
    // A calm install's unset kinds already read calm; it chose the rest.
    if (NotificationService.usesCalmDefaults(prefs)) return const {};
    // Everything off is a choice.
    if (!NotificationService.isEnabled(prefs, kNotificationEnabled)) {
      return const {};
    }
    final keys = [for (final t in kNotificationTypes) t.prefKey];
    final answeredTrim = prefs.getBool(kNotificationTrimShownKey) ?? false;
    final seededAllOn =
        !answeredTrim && keys.every((k) => prefs.getBool(k) ?? true);
    final plan = <String, bool>{};
    for (final key in keys) {
      if (!seededAllOn && prefs.containsKey(key)) continue;
      final calm = NotificationService.calmDefaultOn.contains(key);
      // Store only what changes what the user gets.
      if (NotificationService.isEnabled(prefs, key) != calm) plan[key] = calm;
    }
    return plan;
  }

  /// Applies [plan] once and remembers it ran. Changes to topics go through
  /// [service]. When something changed, Settings → Notifications shows a
  /// one-line note, and the "Too many notifications?" sheet is not offered
  /// on top of it. Returns the changes.
  static Future<Map<String, bool>> run(
    SharedPreferences prefs,
    NotificationService service,
  ) async {
    if (isDone(prefs)) return const {};
    final changes = plan(prefs);
    await prefs.setBool(kCalmMigrationDoneKey, true);
    if (changes.isEmpty) return changes;
    await service.setKinds(prefs, changes);
    await prefs.setBool(kNotificationTrimShownKey, true);
    await prefs.setBool(kCalmMigrationNoteKey, true);
    logAppEvent('notifications_calm_migrated', {
      'kinds_off': changes.values.where((on) => !on).length,
      'kinds_on': changes.values.where((on) => on).length,
    });
    return changes;
  }

  /// Whether Settings shows the "we trimmed your notifications" note.
  static bool showNote(SharedPreferences prefs) =>
      prefs.getBool(kCalmMigrationNoteKey) ?? false;

  static Future<void> dismissNote(SharedPreferences prefs) =>
      prefs.remove(kCalmMigrationNoteKey);
}

/// Pushes nobody opens get fewer. Each push that arrives while the app is
/// closed counts as ignored; opening the app (from a notification or not)
/// resets the count. After [threshold] ignored pushes in a row, and at
/// least [minDaysAway] days since the app was last opened, every kind but
/// Quote of the day goes off. Settings → Notifications says why, with one
/// tap to turn them back on.
abstract final class PushBackoff {
  static const threshold = 7;

  /// So a user who gets many kinds and opens the app every day or two is
  /// never cut back: seven pushes can arrive in a single day.
  static const minDaysAway = 3;

  static int ignoredCount(SharedPreferences prefs) =>
      prefs.getInt(kPushIgnoredCountKey) ?? 0;

  static bool isApplied(SharedPreferences prefs) =>
      prefs.containsKey(kPushBackoffKindsKey);

  /// The kinds the backoff switched off (empty when not in effect).
  static List<String> pausedKinds(SharedPreferences prefs) =>
      prefs.getStringList(kPushBackoffKindsKey) ?? const [];

  /// Kinds that are on beyond Quote of the day.
  static List<String> extraKinds(SharedPreferences prefs) => [
    for (final t in kNotificationTypes)
      if (t.prefKey != kNotificationQuoteOfTheDay &&
          NotificationService.isEnabled(prefs, t.prefKey))
        t.prefKey,
  ];

  /// The app was opened.
  static Future<void> recordOpen(
    SharedPreferences prefs, {
    DateTime? now,
  }) async {
    await prefs.setInt(kPushIgnoredCountKey, 0);
    await prefs.setString(
      kLastAppOpenKey,
      (now ?? DateTime.now()).toIso8601String(),
    );
  }

  /// A push arrived while the app was closed. Returns whether the backoff
  /// should now be applied.
  static Future<bool> recordIgnored(
    SharedPreferences prefs, {
    DateTime? now,
  }) async {
    final count = ignoredCount(prefs) + 1;
    await prefs.setInt(kPushIgnoredCountKey, count);
    return shouldApply(prefs, now: now);
  }

  static bool shouldApply(SharedPreferences prefs, {DateTime? now}) {
    if (isApplied(prefs)) return false;
    if (ignoredCount(prefs) < threshold) return false;
    if (!NotificationService.isEnabled(prefs, kNotificationEnabled)) {
      return false;
    }
    if (extraKinds(prefs).isEmpty) return false;
    final last = DateTime.tryParse(prefs.getString(kLastAppOpenKey) ?? '');
    // Never opened since this version started counting: the count itself
    // is the only evidence, and it took at least [threshold] pushes.
    if (last == null) return true;
    return (now ?? DateTime.now()).difference(last).inDays >= minDaysAway;
  }

  /// Switches every extra kind off and remembers which. Returns them.
  static Future<List<String>> apply(
    SharedPreferences prefs,
    NotificationService service,
  ) async {
    final extras = extraKinds(prefs);
    await prefs.setStringList(kPushBackoffKindsKey, extras);
    await service.setKinds(prefs, {for (final k in extras) k: false});
    logAppEvent('notifications_backoff_applied', {
      'ignored': ignoredCount(prefs),
      'kinds_off': extras.length,
    });
    return extras;
  }

  /// "Turn them back on": the paused kinds go back on.
  static Future<void> restore(
    SharedPreferences prefs,
    NotificationService service,
  ) async {
    final paused = pausedKinds(prefs);
    await clear(prefs);
    await service.setKinds(prefs, {for (final k in paused) k: true});
    logAppEvent('notifications_backoff_restored', {'kinds_on': paused.length});
  }

  /// The user took over (changed a kind in Settings): the note goes.
  static Future<void> clear(SharedPreferences prefs) async {
    await prefs.remove(kPushBackoffKindsKey);
    await prefs.setInt(kPushIgnoredCountKey, 0);
  }
}
