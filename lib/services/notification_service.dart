import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/notification_keys.dart';
import '../constants/notification_types.dart';
import '../constants/series.dart';
import '../constants/shared_preference_keys.dart';
import 'install_cohort.dart';

typedef TopicAction = Future<void> Function(String topic);

/// Turns the on-device daily quote on (schedules the coming days) or off
/// (cancels them). Returns whether it is now scheduled on the device.
typedef DailyQuoteSync = Future<bool> Function(bool on);

class NotificationService {
  /// [subscribe] and [unsubscribe] replace the FCM calls, [dailyQuote] the
  /// on-device schedule (tests). Without [dailyQuote], [defaultDailyQuote].
  NotificationService({
    TopicAction? subscribe,
    TopicAction? unsubscribe,
    DailyQuoteSync? dailyQuote,
  }) : _subscribe = subscribe,
       _unsubscribe = unsubscribe,
       _dailyQuote = dailyQuote;

  final TopicAction? _subscribe;
  final TopicAction? _unsubscribe;
  final DailyQuoteSync? _dailyQuote;

  /// The on-device daily quote, set by PushNotifications at startup. Unset
  /// (tests, a platform without scheduled notifications), Quote of the day
  /// stays an FCM topic, as before.
  static DailyQuoteSync? defaultDailyQuote;

  Future<void> _fcmSubscribe(String topic) async {
    final subscribe = _subscribe;
    if (subscribe != null) return subscribe(topic);
    await FirebaseMessaging.instance.subscribeToTopic(topic);
  }

  Future<void> _fcmUnsubscribe(String topic) async {
    final unsubscribe = _unsubscribe;
    if (unsubscribe != null) return unsubscribe(topic);
    await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
  }

  /// Joins [topic]. Quote of the day is the exception: it is scheduled on
  /// the device, at the user's local morning, and the app leaves the FCM
  /// topic so nobody gets it twice. Only when that can't be done (no quote
  /// to schedule, an unsupported platform) does it join the topic instead.
  /// Every caller (onboarding, Settings, the trim sheet, the launch
  /// re-sync) goes through here, so the rule holds everywhere.
  Future<void> subscribeToTopic(String topic) async {
    if (topic == kNotificationQuoteOfTheDayTopic && await _syncLocal(true)) {
      await _fcmUnsubscribe(topic);
      return;
    }
    await _fcmSubscribe(topic);
  }

  /// Leaves [topic]; for Quote of the day, also cancels the device schedule.
  Future<void> unsubscribeFromTopic(String topic) async {
    if (topic == kNotificationQuoteOfTheDayTopic) await _syncLocal(false);
    await _fcmUnsubscribe(topic);
  }

  Future<bool> _syncLocal(bool on) async {
    final sync = _dailyQuote ?? defaultDailyQuote;
    if (sync == null) return false;
    try {
      return await sync(on);
    } catch (e) {
      debugPrint('Daily quote schedule failed: $e');
      return false;
    }
  }

  /// Re-applies Quote of the day from its preferences (time changed, the
  /// app came back after a while): schedules the coming days, or cancels.
  Future<void> syncDailyQuote() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      followPushesOn(prefs, kNotificationQuoteOfTheDay)
          ? await subscribeToTopic(kNotificationQuoteOfTheDayTopic)
          : await unsubscribeFromTopic(kNotificationQuoteOfTheDayTopic);
    } catch (e) {
      debugPrint('Could not sync Quote of the day: $e');
    }
  }

  /// Stores [values] (pref key → on) and (un)subscribes each kind to match.
  /// Prefs first, so they apply offline; FCM queues topic changes made
  /// offline, and if one fails the kind still shows its new state in
  /// Settings and can be toggled again there. A kind only subscribes while
  /// the master switch is on.
  Future<void> setKinds(
    SharedPreferences prefs,
    Map<String, bool> values,
  ) async {
    for (final e in values.entries) {
      await prefs.setBool(e.key, e.value);
    }
    final master = isEnabled(prefs, kNotificationEnabled);
    for (final e in values.entries) {
      try {
        await syncKind(e.key, master && e.value);
      } catch (err) {
        debugPrint('Could not sync ${e.key}: $err');
      }
    }
  }

  /// (Un)subscribes one kind's topics: its fixed topic, or every followed
  /// title's or author's.
  Future<void> syncKind(String prefKey, bool on) async {
    final type = kNotificationTypes.firstWhere((t) => t.prefKey == prefKey);
    final topic = type.topic;
    if (topic != null) {
      on ? await subscribeToTopic(topic) : await unsubscribeFromTopic(topic);
    } else if (prefKey == kNotificationFollowedTitles) {
      await syncFollowedTitleTopics(on);
    } else if (prefKey == kNotificationFollowedPeople) {
      await syncFollowedAuthorTopics(on);
    }
  }

  // --- Defaults for unset preferences -----------------------------------------
  // Installs that ran an earlier version started with every kind on and keep
  // that: their stored values win, and a key they never stored still reads as
  // on. New installs start calm, with only Quote of the day on.

  static const _calmDefaults = 'calm';
  static const _legacyDefaults = 'legacy';

  /// The kinds a new install starts with: one quote a day. "People you
  /// follow" and "New from titles you follow" only reach someone who
  /// follows an author or a title, which they choose one by one. The weekly
  /// series (Unsung Legends) are one push a week and start on too.
  static const Set<String> calmDefaultOn = {
    kNotificationQuoteOfTheDay,
    kNotificationFollowedPeople,
    kNotificationFollowedTitles,
    ...kSeriesDefaultOnPrefKeys,
  };

  /// Keys only an install that has already run (an older version) can have.
  static List<String> get _priorInstallKeys => [
    kNotificationsInitializedKey,
    kHasSeenNotificationPrompt,
    kNotificationEnabled,
    kOnboardingShownKey,
    kHasSelectedInterestsKey,
    for (final t in kNotificationTypes) t.prefKey,
  ];

  /// Whether this install uses the calm defaults. Decided on the first call
  /// and stored, so the answer never changes: any trace of an earlier run
  /// means legacy (all on, exactly as before), a clean slate means calm.
  static bool usesCalmDefaults(SharedPreferences prefs) {
    final stored = prefs.getString(kNotificationDefaultsKey);
    if (stored != null) return stored == _calmDefaults;
    // The in-memory cache updates synchronously; the disk write follows.
    final calm = !_priorInstallKeys.any(prefs.containsKey);
    unawaited(_store(prefs, calm));
    return calm;
  }

  static Future<bool> _store(SharedPreferences prefs, bool calm) =>
      prefs.setString(
        kNotificationDefaultsKey,
        calm ? _calmDefaults : _legacyDefaults,
      );

  /// Decides and persists [usesCalmDefaults] now. Called from main() before
  /// the first frame, so onboarding can't be mistaken for an earlier run.
  /// Settles the [InstallCohort] at the same moment, for the same reason.
  static Future<void> resolveDefaults() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await InstallCohort.resolve(prefs);
      if (prefs.containsKey(kNotificationDefaultsKey)) return;
      await _store(prefs, !_priorInstallKeys.any(prefs.containsKey));
    } catch (e) {
      debugPrint('Could not resolve notification defaults: $e');
    }
  }

  /// What a notification preference with no stored value means. The master
  /// switch defaults on for everyone.
  static bool defaultFor(SharedPreferences prefs, String key) {
    if (key == kNotificationEnabled) return true;
    return !usesCalmDefaults(prefs) || calmDefaultOn.contains(key);
  }

  /// A notification preference: the stored value, else [defaultFor].
  static bool isEnabled(SharedPreferences prefs, String key) =>
      prefs.getBool(key) ?? defaultFor(prefs, key);

  /// `title_<slug>` topics for every followed title.
  static Future<List<String>> followedTitleTopics() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kFollowedTitleSlugsKey);
    if (raw == null) return const [];
    final map = json.decode(raw) as Map<String, dynamic>;
    return [
      for (final slug in map.values) '$kNotificationTitleTopicPrefix$slug',
    ];
  }

  /// The `author_<slug>` topic for an author, or null for a slug FCM would
  /// refuse as a topic name (the backend skips those too).
  static String? authorTopic(String slug) =>
      RegExp(r'^[a-zA-Z0-9_.~%-]{1,880}$').hasMatch(slug)
      ? '$kNotificationAuthorTopicPrefix$slug'
      : null;

  /// `author_<slug>` topics for every followed author.
  static Future<List<String>> followedAuthorTopics() async {
    final prefs = await SharedPreferences.getInstance();
    return [
      for (final slug in prefs.getStringList(kFollowedAuthorsKey) ?? const [])
        ?authorTopic(slug),
    ];
  }

  /// Whether following should subscribe to a topic right now: the master
  /// switch and the kind's own switch ([prefKey]) are both on.
  static bool followPushesOn(SharedPreferences prefs, String prefKey) =>
      isEnabled(prefs, kNotificationEnabled) && isEnabled(prefs, prefKey);

  /// Joins [topic] on follow (when [followPushesOn] for [prefKey]) and leaves
  /// it on unfollow. Best effort: offline or FCM not ready, the next launch
  /// or a Settings change re-syncs.
  Future<void> syncFollow({
    required String topic,
    required bool following,
    required String prefKey,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!following) {
        await unsubscribeFromTopic(topic);
      } else if (followPushesOn(prefs, prefKey)) {
        await subscribeToTopic(topic);
      }
    } catch (e) {
      debugPrint('Could not sync topic $topic: $e');
    }
  }

  /// Every fixed topic the app can subscribe to (the per-title and
  /// per-author ones come from [followedTitleTopics] and
  /// [followedAuthorTopics]).
  static List<String> get allTopics => [
    kNotificationAllTopic,
    for (final t in kNotificationTypes)
      if (t.topic != null) t.topic!,
  ];

  Future<void> subscribeToAllTopic() async {
    for (final topic in allTopics) {
      await subscribeToTopic(topic);
    }
    await syncFollowedTitleTopics(true);
    await syncFollowedAuthorTopics(true);
  }

  Future<void> unsubscribeFromAllTopic() async {
    for (final topic in allTopics) {
      await unsubscribeFromTopic(topic);
    }
    await syncFollowedTitleTopics(false);
    await syncFollowedAuthorTopics(false);
  }

  /// Subscribes to (or leaves) every followed title's topic.
  Future<void> syncFollowedTitleTopics(bool enabled) async {
    for (final topic in await followedTitleTopics()) {
      enabled
          ? await subscribeToTopic(topic)
          : await unsubscribeFromTopic(topic);
    }
  }

  /// Subscribes to (or leaves) every followed author's topic.
  Future<void> syncFollowedAuthorTopics(bool enabled) async {
    for (final topic in await followedAuthorTopics()) {
      enabled
          ? await subscribeToTopic(topic)
          : await unsubscribeFromTopic(topic);
    }
  }

  /// Subscribes to each topic whose preference is on. A missing preference
  /// follows [defaultFor]: on for existing installs (so kinds added later,
  /// such as Friday night lines, reach them), only Quote of the day for new
  /// ones. Runs on every launch; never unsubscribes.
  Future<void> enableNotificationsBasedOnPreferences() async {
    final preferences = await SharedPreferences.getInstance();
    if (!isEnabled(preferences, kNotificationEnabled)) {
      if (kDebugMode) {
        print('Global notifications are disabled. Skipping subscriptions.');
      }
      return;
    }
    for (final type in kNotificationTypes) {
      if (!isEnabled(preferences, type.prefKey)) continue;
      if (type.topic != null) {
        await subscribeToTopic(type.topic!);
      } else if (type.prefKey == kNotificationFollowedTitles) {
        await syncFollowedTitleTopics(true);
      } else if (type.prefKey == kNotificationFollowedPeople) {
        await syncFollowedAuthorTopics(true);
      }
    }
  }

  /// Once per install, stores the default for every notification preference
  /// that has no value yet (stored values are never overwritten), then
  /// subscribes accordingly.
  Future<void> initializeNotificationPreferencesOnce() async {
    final preferences = await SharedPreferences.getInstance();
    await enableNotificationsBasedOnPreferences();
    if (preferences.getBool(kNotificationsInitializedKey) == true) return;

    for (final key in [
      kNotificationEnabled,
      for (final type in kNotificationTypes) type.prefKey,
    ]) {
      if (preferences.containsKey(key)) continue;
      await preferences.setBool(key, defaultFor(preferences, key));
    }
    await preferences.setBool(kNotificationsInitializedKey, true);
    await enableNotificationsBasedOnPreferences();
  }

  // --- Quiet hours ------------------------------------------------------------
  // Enforced locally: foreground notifications inside the window are not
  // shown. TODO(backend): send the window with the FCM token so scheduled
  // pushes skip it server-side too.

  static const int defaultQuietStart = 22 * 60;
  static const int defaultQuietEnd = 7 * 60;

  static Future<({bool enabled, int start, int end})> quietHours() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      enabled: prefs.getBool(kQuietHoursEnabledKey) ?? true,
      start: prefs.getInt(kQuietHoursStartKey) ?? defaultQuietStart,
      end: prefs.getInt(kQuietHoursEndKey) ?? defaultQuietEnd,
    );
  }

  static Future<bool> isQuietNow([DateTime? at]) async {
    final q = await quietHours();
    if (!q.enabled) return false;
    final now = at ?? DateTime.now();
    return inQuietWindow(now.hour * 60 + now.minute, q.start, q.end);
  }

  /// Whether [minute] (after midnight) falls in the window [start, end).
  /// A window can wrap midnight (22:00 → 07:00).
  static bool inQuietWindow(int minute, int start, int end) => start <= end
      ? minute >= start && minute < end
      : minute >= start || minute < end;
}
