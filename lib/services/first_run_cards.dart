import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/shared_preference_keys.dart';
import 'app_analytics.dart';
import 'first_run.dart';

/// The setup pieces a content-first install meets on Today, after it has
/// seen some content, plus the existing starter path card. [wire] is the
/// `card` analytics parameter.
enum OnboardingCard {
  interests('interests'),
  notifications('notifications'),
  widget('widget'),
  starter('starter');

  final String wire;
  const OnboardingCard(this.wire);
}

/// What the user did with a card: the card's own action, "Not now" (back
/// on a later day) or the close button (gone for good).
enum OnboardingCardAction { accept, dismiss, later }

/// `onboarding_card_shown`. Never throws.
void logOnboardingCardShown(
  OnboardingCard card, [
  Map<String, Object> extra = const {},
]) => logAppEvent('onboarding_card_shown', {'card': card.wire, ...extra});

/// `onboarding_card_action`. Never throws.
void logOnboardingCardAction(
  OnboardingCard card,
  OnboardingCardAction action, [
  Map<String, Object> extra = const {},
]) => logAppEvent('onboarding_card_action', {
  'card': card.wire,
  'action': action.name,
  ...extra,
});

/// What happened on the install day, for `day0_actions`.
@immutable
class Day0Counts {
  final int saves;
  final int shares;
  final int scenes;
  final int facts;
  final int views;
  const Day0Counts({
    this.saves = 0,
    this.shares = 0,
    this.scenes = 0,
    this.facts = 0,
    this.views = 0,
  });

  /// The four actions the funnel compares (views are separate).
  int get total => saves + shares + scenes + facts;

  Day0Counts add({
    int saves = 0,
    int shares = 0,
    int scenes = 0,
    int facts = 0,
    int views = 0,
  }) => Day0Counts(
    saves: this.saves + saves,
    shares: this.shares + shares,
    scenes: this.scenes + scenes,
    facts: this.facts + facts,
    views: this.views + views,
  );

  Map<String, int> toJson() => {
    's': saves,
    'sh': shares,
    'sc': scenes,
    'f': facts,
    'v': views,
  };

  factory Day0Counts.fromJson(Map<String, dynamic> j) => Day0Counts(
    saves: j['s'] as int? ?? 0,
    shares: j['sh'] as int? ?? 0,
    scenes: j['sc'] as int? ?? 0,
    facts: j['f'] as int? ?? 0,
    views: j['v'] as int? ?? 0,
  );
}

/// Content-first setup, as cards on Today instead of pages before it.
///
/// No card shows until the user has engaged in this run: read
/// [readsToEngage] lines, or saved, shared, answered a fact or opened a
/// scene. Then one card at a time, in this order:
/// 1. notifications, until the primer has been seen (any answer);
/// 2. interests, until some are picked;
/// 3. the widget, from the second day on, until its step has been seen.
/// "Not now" hides a card until a later day; the close button for good.
///
/// Also counts what the install day held and logs `day0_actions` each time
/// the app goes to the background that day.
///
/// Legacy installs never see a card: [visibleCard] is always null for them.
class FirstRunCards extends ChangeNotifier {
  FirstRunCards({DateTime Function()? clock, bool? widgetsSupported})
    : _clock = clock ?? DateTime.now,
      _widgetsSupported = widgetsSupported;

  static final instance = FirstRunCards();

  /// Lines read in a run before it counts as engaged.
  static const readsToEngage = 3;

  final DateTime Function() _clock;
  final bool? _widgetsSupported;
  SharedPreferences? _prefs;
  StreamSubscription<AppEvent>? _events;
  AppLifecycleListener? _lifecycle;
  Future<void>? _starting;

  // Persisted.
  String? _installDay;
  Day0Counts _day0 = const Day0Counts();
  int _day0Logs = 0;
  Set<OnboardingCard> _dismissed = {};
  Map<OnboardingCard, String> _snoozedOn = {};

  // This run only.
  int _runReads = 0;
  int _runActions = 0;
  final Set<OnboardingCard> _shownThisRun = {};

  /// Listens for engagement and the app going to the background. Called by
  /// the router after the flow is resolved. Runs once; never throws.
  Future<void> start() => _starting ??= () async {
    try {
      await attach(await SharedPreferences.getInstance());
      _lifecycle ??= AppLifecycleListener(
        onPause: logDay0,
        // A new day may have started while the app was in the background.
        onResume: notifyListeners,
      );
    } catch (e) {
      debugPrint('First-run cards failed to start: $e');
    }
  }();

  /// [start] without the lifecycle hook; [events] replaces [AppEvents].
  @visibleForTesting
  Future<void> attach(
    SharedPreferences prefs, {
    Stream<AppEvent>? events,
  }) async {
    _prefs = prefs;
    _read(prefs);
    if (_active && _installDay == null) {
      _installDay = _today;
      await _save();
    }
    _events ??= (events ?? AppEvents.stream).listen(
      (e) => unawaited(onEvent(e.name, e.params)),
    );
  }

  bool get _active {
    final prefs = _prefs;
    return prefs != null && FirstRun.isContentFirstIn(prefs);
  }

  bool get _widgets =>
      _widgetsSupported ??
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS));

  String get _today => _dayOf(_clock());

  static String _dayOf(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  /// Calendar days since install, counting the install day as 1; 0 if
  /// unknown.
  int get day {
    final first = DateTime.tryParse(_installDay ?? '');
    if (first == null) return 0;
    final now = _clock();
    final today = DateTime.utc(now.year, now.month, now.day);
    final start = DateTime.utc(first.year, first.month, first.day);
    return today.difference(start).inDays + 1;
  }

  bool get isInstallDay => day == 1;

  Day0Counts get day0 => _day0;

  /// Engaged in this run: enough lines read, or anything done.
  bool get engaged => _runActions > 0 || _runReads >= readsToEngage;

  bool _flag(String key) => _prefs?.getBool(key) ?? false;

  /// Already done through its page, whatever the answer there.
  bool isComplete(OnboardingCard card) => switch (card) {
    OnboardingCard.notifications => _flag(kHasSeenNotificationPrompt),
    OnboardingCard.interests => _flag(kHasSelectedInterestsKey),
    OnboardingCard.widget => _flag(kQuoteWidgetIntroShownKey),
    OnboardingCard.starter => true,
  };

  bool _eligible(OnboardingCard card) {
    if (isComplete(card) || _dismissed.contains(card)) return false;
    if (_snoozedOn[card] == _today) return false;
    return switch (card) {
      OnboardingCard.widget => _widgets && day >= 2,
      _ => true,
    };
  }

  /// The card to show on Today, or null.
  OnboardingCard? get visibleCard {
    if (!_active || !engaged) return null;
    for (final card in const [
      OnboardingCard.notifications,
      OnboardingCard.interests,
      OnboardingCard.widget,
    ]) {
      if (_eligible(card)) return card;
    }
    return null;
  }

  /// Logs `onboarding_card_shown`, once per card per run.
  void markShown(OnboardingCard card) {
    if (!_shownThisRun.add(card)) return;
    logOnboardingCardShown(card, {'day': day});
  }

  /// The card's action was tapped; the page it opens settles the rest.
  void accept(OnboardingCard card) =>
      logOnboardingCardAction(card, OnboardingCardAction.accept, {'day': day});

  /// "Not now": back on a later day.
  Future<void> later(OnboardingCard card) async {
    _snoozedOn = {..._snoozedOn, card: _today};
    logOnboardingCardAction(card, OnboardingCardAction.later, {'day': day});
    await _save();
    notifyListeners();
  }

  /// Closed: never again.
  Future<void> dismiss(OnboardingCard card) async {
    _dismissed = {..._dismissed, card};
    logOnboardingCardAction(card, OnboardingCardAction.dismiss, {'day': day});
    await _save();
    notifyListeners();
  }

  /// Re-reads the flags the setup pages set (back from one of them).
  void refresh() => notifyListeners();

  /// Counts engagement, and on the install day what it was.
  Future<void> onEvent(String name, Map<String, Object> params) async {
    if (!_active) return;
    final wasVisible = visibleCard;
    var counts = const Day0Counts();
    switch (name) {
      case 'favorite_toggled' when params['saved'] == 'true':
        counts = counts.add(saves: 1);
      case 'content_shared' || 'facts_score_shared':
        counts = counts.add(shares: 1);
      case 'facts_game_answered':
        counts = counts.add(facts: 1);
      case 'item_viewed':
        counts = counts.add(
          views: 1,
          scenes: params['kind'] == 'scene' ? 1 : 0,
        );
      default:
        return;
    }
    _runReads += counts.views;
    // A scene read on Today counts as a view, not as engagement on its own.
    _runActions += counts.saves + counts.shares + counts.facts;
    if (isInstallDay) {
      _day0 = _day0.add(
        saves: counts.saves,
        shares: counts.shares,
        scenes: counts.scenes,
        facts: counts.facts,
        views: counts.views,
      );
      await _save();
    }
    if (visibleCard != wasVisible) notifyListeners();
  }

  /// `day0_actions` with the install day's totals so far. Logged each time
  /// the app goes to the background on the install day (the last one of the
  /// day holds the final counts; `session` numbers them).
  Future<void> logDay0() async {
    if (!_active || !isInstallDay) return;
    _day0Logs++;
    logAppEvent('day0_actions', {
      'saves': _day0.saves,
      'shares': _day0.shares,
      'scenes_viewed': _day0.scenes,
      'facts_answered': _day0.facts,
      'items_viewed': _day0.views,
      'total': _day0.total,
      'session': _day0Logs,
    });
    await _save();
  }

  void _read(SharedPreferences prefs) {
    _installDay = null;
    _day0 = const Day0Counts();
    _day0Logs = 0;
    _dismissed = {};
    _snoozedOn = {};
    final raw = prefs.getString(kFirstRunCardsKey);
    if (raw == null) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      OnboardingCard? parse(Object? wire) {
        for (final c in OnboardingCard.values) {
          if (c.wire == wire) return c;
        }
        return null;
      }

      _installDay = json['installDay'] as String?;
      _day0 = Day0Counts.fromJson(
        (json['day0'] as Map?)?.cast<String, dynamic>() ?? const {},
      );
      _day0Logs = json['day0Logs'] as int? ?? 0;
      _dismissed = {
        for (final w in json['dismissed'] as List? ?? const []) ?parse(w),
      };
      _snoozedOn = {
        for (final e in (json['snoozed'] as Map? ?? const {}).entries)
          ?parse(e.key): '${e.value}',
      };
    } catch (e) {
      // Unreadable: start over rather than fail. Only cards are affected.
      debugPrint('First-run cards unreadable: $e');
    }
  }

  Future<void> _save() async {
    try {
      await _prefs?.setString(
        kFirstRunCardsKey,
        jsonEncode({
          'installDay': _installDay,
          'day0': _day0.toJson(),
          'day0Logs': _day0Logs,
          'dismissed': [for (final c in _dismissed) c.wire],
          'snoozed': {for (final e in _snoozedOn.entries) e.key.wire: e.value},
        }),
      );
    } catch (e) {
      debugPrint('First-run cards not saved: $e');
    }
  }

  @visibleForTesting
  Future<void> debugDetach() async {
    await _events?.cancel();
    _events = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    _prefs = null;
    _starting = null;
    _runReads = 0;
    _runActions = 0;
    _shownThisRun.clear();
  }
}
