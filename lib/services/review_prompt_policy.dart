import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The positive moment right before a review request.
enum ReviewTrigger {
  save('save'),
  share('share'),
  factCorrect('fact_correct');

  const ReviewTrigger(this.wire);
  final String wire;
}

/// When to ask the OS for its native review dialog. All state lives in
/// SharedPreferences; the clock is injectable so the schedule is testable.
///
/// - **Usage:** every app open (start and resume) is recorded; the number of
///   distinct local days with an open is counted, and the first open kept.
/// - **Eligible:** from the [minActiveDays]th distinct day of use on.
/// - **Spacing:** at least [reaskAfter] after the last request.
/// - **At most [maxAsks] requests ever.**
/// - Never in the first session and at most once per session (the caller
///   keeps those flags; see `ReviewPrompt`).
///
/// The OS has its own quota and may show nothing, so a request is best
/// effort; it still counts here.
class ReviewPromptPolicy {
  ReviewPromptPolicy(this._prefs, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  static const minActiveDays = 3;
  static const reaskAfter = Duration(days: 60);
  static const maxAsks = 3;

  @visibleForTesting
  static const kFirstOpen = 'review-prompt-first-open';
  @visibleForTesting
  static const kActiveDays = 'review-prompt-active-days';
  @visibleForTesting
  static const kLastActiveDay = 'review-prompt-last-active-day';

  /// Requests so far. Asks of the old "Enjoying Quotely?" sheet (removed)
  /// count too, so nobody is asked more than [maxAsks] times in all.
  @visibleForTesting
  static const kTimesAsked = 'review-prompt-times-asked';
  @visibleForTesting
  static const kLastAsked = 'review-prompt-last-asked';

  /// Set once review_prompt_eligible has been logged.
  @visibleForTesting
  static const kEligibleLogged = 'review-prompt-eligible-logged';

  /// Written by the old sheet; deleted on the next app open.
  @visibleForTesting
  static const obsoleteKeys = [
    'review-prompt-last-yes',
    'review-prompt-last-answer',
  ];

  DateTime? _date(String key) {
    final raw = _prefs.getString(key);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  static String _day(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-'
      '${t.month.toString().padLeft(2, '0')}-'
      '${t.day.toString().padLeft(2, '0')}';

  DateTime? get firstOpen => _date(kFirstOpen);
  int get activeDays => _prefs.getInt(kActiveDays) ?? 0;
  int get timesAsked => _prefs.getInt(kTimesAsked) ?? 0;
  DateTime? get lastAsked => _date(kLastAsked);
  bool get eligibleLogged => _prefs.getBool(kEligibleLogged) ?? false;

  /// Whole days since the first open (0 on the first day).
  int get daysSinceInstall {
    final first = firstOpen;
    return first == null ? 0 : _clock().difference(first).inDays;
  }

  /// Records an app open: sets the first-open date once, and counts today
  /// as an active day if it isn't already. Returns true for the very first
  /// open on this install, which starts the first session.
  Future<bool> recordAppOpen() async {
    final now = _clock();
    final isFirst = firstOpen == null;
    if (isFirst) {
      await _prefs.setString(kFirstOpen, now.toIso8601String());
    }
    final today = _day(now);
    if (_prefs.getString(kLastActiveDay) != today) {
      await _prefs.setString(kLastActiveDay, today);
      await _prefs.setInt(kActiveDays, activeDays + 1);
    }
    for (final key in obsoleteKeys) {
      if (_prefs.containsKey(key)) await _prefs.remove(key);
    }
    return isFirst;
  }

  /// Used the app on enough distinct days.
  bool get usedEnough => firstOpen != null && activeDays >= minActiveDays;

  /// Whether a request is allowed now (ignoring the session rules).
  bool get isDue {
    if (!usedEnough) return false;
    if (timesAsked >= maxAsks) return false;
    final asked = lastAsked;
    if (asked != null && _clock().difference(asked) < reaskAfter) return false;
    return true;
  }

  /// True the first time the user is [usedEnough]; marks it so later calls
  /// return false. The caller logs review_prompt_eligible.
  Future<bool> claimFirstEligible() async {
    if (!usedEnough || eligibleLogged) return false;
    await _prefs.setBool(kEligibleLogged, true);
    return true;
  }

  /// Call when the OS is asked: it counts toward [maxAsks] and starts the
  /// [reaskAfter] wait, whether or not the OS showed anything.
  Future<void> recordAsked() async {
    await _prefs.setInt(kTimesAsked, timesAsked + 1);
    await _prefs.setString(kLastAsked, _clock().toIso8601String());
  }
}
