import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../constants/shared_preference_keys.dart';
import '../constants/urls.dart';
import '../database/database.dart';
import '../dtos/quote_of_the_day_dto.dart';
import '../navigation/routes.dart';
import '../service_locator/init_service_locators.dart';
import '../services/app_analytics.dart';
import '../services/local_first.dart';
import '../services/notification_policy.dart';
import '../services/notification_service.dart';
import '../services/retractions.dart';
import 'push_notification.dart';

/// One scheduled daily quote.
typedef DailyQuotePick = ({
  String title,
  String body,
  String route,
  String source,
});

/// Quote of the day as a notification scheduled on the device, so it
/// arrives at the user's own morning ([DailyQuoteTime], default 8:00 local)
/// wherever they live, instead of one UTC moment for everyone.
///
/// Each sync schedules the next [days] mornings as one-shot notifications,
/// each at an absolute instant computed from the local calendar (correct
/// across daylight-saving changes, no time zone database needed), each with
/// its own quote: today's Quote of the day when the app has it cached and
/// the first morning is today, otherwise quotes from the library on the
/// device. It runs at every launch and when the app comes back after a few
/// hours, so the queue keeps rolling forward for anyone who opens Quotely
/// now and then; someone who doesn't open it for [days] days stops getting
/// it, the gentlest backoff there is.
abstract final class DailyQuote {
  static const firstId = 8100;
  static const days = 14;

  /// How long a schedule is fresh enough that coming back to the app
  /// doesn't redo it.
  static const refreshAfter = Duration(hours: 6);

  /// Android and iOS schedule notifications; elsewhere the FCM topic stays.
  static bool get supported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static final _plugin = FlutterLocalNotificationsPlugin();

  /// [DailyQuoteSync]: schedules the coming mornings ([on]) or cancels them.
  /// Returns whether they are scheduled. On a failure halfway, nothing stays
  /// scheduled, so the FCM fallback can't double up.
  static Future<bool> sync(bool on) async {
    if (!supported) return false;
    final prefs = await SharedPreferences.getInstance();
    await _cancelAll();
    if (!on) {
      await prefs.remove(kDailyQuoteScheduledAtKey);
      return false;
    }
    try {
      final quiet = await NotificationService.quietHours();
      final minutes = DailyQuoteTime.effectiveMinutes(
        DailyQuoteTime.minutes(prefs),
        quietEnabled: quiet.enabled,
        quietStart: quiet.start,
        quietEnd: quiet.end,
      );
      final now = DateTime.now();
      final times = DailyQuoteTime.nextFireTimes(now, minutes, count: days);
      final picks = await _pick(times, now);
      if (picks.isEmpty) return false;
      for (var i = 0; i < picks.length; i++) {
        final pick = picks[i];
        await _plugin.zonedSchedule(
          id: firstId + i,
          // The instant, in UTC: the local wall-clock time was already
          // resolved by DateTime, and UTC needs no time zone data.
          scheduledDate: tz.TZDateTime.from(times[i], tz.UTC),
          notificationDetails: _details(pick.body),
          // Inexact: no exact-alarm permission, a few minutes' drift at
          // most, and the OS can batch it with other wake-ups.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: pick.title,
          body: pick.body,
          payload: jsonEncode({
            'routeName': pick.route,
            'kind': NotificationKind.qotdLocal,
            'source': pick.source,
          }),
        );
      }
      await prefs.setString(kDailyQuoteScheduledAtKey, now.toIso8601String());
      logAppEvent('notification_scheduled', {
        'kind': NotificationKind.qotdLocal,
        'minutes': minutes,
        'count': picks.length,
        'first_source': picks.first.source,
      });
      return true;
    } catch (e) {
      await _cancelAll();
      rethrow;
    }
  }

  /// Whether the schedule is older than [refreshAfter] (or missing).
  static bool isStale(SharedPreferences prefs, {DateTime? now}) {
    final at = DateTime.tryParse(
      prefs.getString(kDailyQuoteScheduledAtKey) ?? '',
    );
    if (at == null) return true;
    return (now ?? DateTime.now()).difference(at) >= refreshAfter;
  }

  static Future<void> _cancelAll() async {
    for (var i = 0; i < days; i++) {
      await _plugin.cancel(id: firstId + i);
    }
  }

  static NotificationDetails _details(String body) => NotificationDetails(
    android: AndroidNotificationDetails(
      PushNotifications.channelId,
      'Quotely Notifications',
      channelDescription: 'Notifications for new releases and updates.',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@drawable/ic_notification',
      color: const Color(0xFFA5492B), // QBrand.accent
      styleInformation: BigTextStyleInformation(body),
    ),
    iOS: const DarwinNotificationDetails(),
  );

  /// One quote per time in [times]: today's Quote of the day for a morning
  /// that is today, then library quotes.
  static Future<List<DailyQuotePick>> _pick(
    List<DateTime> times,
    DateTime now,
  ) async {
    final qotd = await _cachedQuoteOfTheDay();
    final library = await _libraryQuotes(times.length, exceptId: qotd?.id);
    final picks = <DailyQuotePick>[];
    var next = 0;
    for (final at in times) {
      if (picks.isEmpty && qotd != null && _sameDay(at, now)) {
        picks.add(qotd.pick);
      } else if (next < library.length) {
        picks.add(library[next++]);
      } else {
        break;
      }
    }
    return picks;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _body(String content, String author) =>
      '${content.trim()} — $author';

  static Future<({String id, DailyQuotePick pick})?>
  _cachedQuoteOfTheDay() async {
    try {
      final body = await LocalFirst.peek(
        '$kApiUrl/$kGetTodayQuoteOfTheDay',
        todayOnly: true,
      );
      if (body == null) return null;
      final dto = QuoteOfTheDayDto.fromJson(
        json.decode(body) as Map<String, dynamic>,
      );
      return (
        id: dto.quoteId,
        pick: (
          title: '🌟 Quote of the Day',
          body: _body(dto.content, dto.author),
          // The same screen the Quote of the day push opens.
          route: '/quote-of-the-day',
          source: 'qotd',
        ),
      );
    } catch (e) {
      debugPrint('Daily quote: no cached Quote of the day: $e');
      return null;
    }
  }

  /// Up to [count] random short quotes from the library on the device,
  /// never one the backend has retracted.
  static Future<List<DailyQuotePick>> _libraryQuotes(
    int count, {
    String? exceptId,
  }) async {
    if (!getIt.isRegistered<AppDatabase>()) return const [];
    await Retractions.load();
    final db = getIt.get<AppDatabase>();
    final rows =
        await (db.select(db.quotes)
              ..where((q) => q.length.isSmallerOrEqualValue(220))
              ..orderBy([(_) => OrderingTerm.random()])
              ..limit(count * 2))
            .get();
    return [
      for (final q in rows)
        if (q.id != exceptId &&
            q.content.trim().isNotEmpty &&
            !Retractions.isRetracted('quote:${q.id}'))
          (
            title: '🌟 Your daily quote',
            body: _body(q.content, q.author),
            route: q.authorSlug.isEmpty
                ? Routes.today
                : Routes.author(q.authorSlug),
            source: 'library',
          ),
    ].take(count).toList();
  }
}
