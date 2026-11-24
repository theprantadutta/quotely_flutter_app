import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../navigation/app_navigation.dart';
import '../services/app_analytics.dart';
import '../services/review_prompt_policy.dart';
import '../services/store_review.dart';

export '../services/review_prompt_policy.dart' show ReviewTrigger;

/// App-wide hooks for the review request: the OS's native in-app review
/// dialog, asked for right after a positive moment (a save, a share, a
/// right True/False answer) once [ReviewPromptPolicy] allows it. No sheet
/// of our own comes first: store rules forbid asking the user's opinion
/// before the review dialog.
abstract final class ReviewPrompt {
  /// Clock for the policy. Replaceable in tests.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// The navigator whose top route [appIsCalm] checks. Replaceable in tests.
  @visibleForTesting
  static GlobalKey<NavigatorState> navigatorKey =
      AppNavigation.rootNavigatorKey;

  /// `--dart-define=QUOTELY_REVIEW_DEBUG=true`: for checking the flow on a
  /// device. Skips the days-of-use, first-session, spacing and lifetime
  /// rules (once per session still holds). Never ship a build with it.
  static const _debugForce = bool.fromEnvironment('QUOTELY_REVIEW_DEBUG');

  /// Null until [start] knows whether this process began the install's
  /// first session; no request until then.
  static bool? _firstSession;
  static bool _requestedThisSession = false;
  static bool _waiting = false;
  static AppLifecycleListener? _lifecycle;

  @visibleForTesting
  static void resetSession({bool firstSession = false}) {
    _firstSession = firstSession;
    _requestedThisSession = false;
    _waiting = false;
  }

  static Future<ReviewPromptPolicy> policy() async =>
      ReviewPromptPolicy(await SharedPreferences.getInstance(), clock: clock);

  /// Counts today as a day of use now and on every resume, and logs
  /// review_prompt_eligible the first time the user qualifies. Never throws.
  static Future<void> start() async {
    Future<void> record({required bool coldStart}) async {
      try {
        final p = await policy();
        final first = await p.recordAppOpen();
        if (coldStart) _firstSession = first;
        if (await p.claimFirstEligible()) {
          logAppEvent('review_prompt_eligible', {
            'active_days': p.activeDays,
            'days_since_install': p.daysSinceInstall,
          });
        }
      } catch (e) {
        debugPrint('Recording app use failed: $e');
      }
    }

    _lifecycle ??= AppLifecycleListener(
      onResume: () => unawaited(record(coldStart: false)),
    );
    await record(coldStart: true);
  }

  /// Call right after a positive moment. Fire and forget; never throws.
  static void afterPositiveMoment(ReviewTrigger trigger) =>
      unawaited(onPositiveMoment(trigger));

  /// Asks the OS for a review if the policy allows it, once the moment has
  /// settled: waits [settle] (the heart animates, the share sheet closes, the
  /// answer shows), then asks only while [isCalm] holds (default
  /// [appIsCalm]). If it isn't calm, checks again every [retryEvery], up to
  /// [attempts] times, then leaves it for the next positive moment.
  @visibleForTesting
  static Future<void> onPositiveMoment(
    ReviewTrigger trigger, {
    Duration settle = const Duration(seconds: 2),
    Duration retryEvery = const Duration(seconds: 3),
    int attempts = 5,
    bool Function()? isCalm,
  }) async {
    if (!_mayAskThisSession || _waiting) return;
    try {
      if (!_isDue(await policy())) return;
      _waiting = true;
      await Future<void>.delayed(settle);
      for (var i = 0; i < attempts; i++) {
        if (!_mayAskThisSession) return;
        if ((isCalm ?? appIsCalm)()) {
          await _request(trigger);
          return;
        }
        await Future<void>.delayed(retryEvery);
      }
    } catch (e) {
      debugPrint('Review request failed: $e');
    } finally {
      _waiting = false;
    }
  }

  static bool get _mayAskThisSession =>
      !_requestedThisSession && (_debugForce || _firstSession == false);

  static bool _isDue(ReviewPromptPolicy p) => _debugForce || p.isDue;

  static Future<void> _request(ReviewTrigger trigger) async {
    final p = await policy();
    if (!_mayAskThisSession || !_isDue(p)) return;
    _requestedThisSession = true;
    await p.recordAsked();
    logAppEvent('review_requested', {
      'trigger': trigger.wire,
      'active_days': p.activeDays,
      'times_asked': p.timesAsked,
    });
    await requestInAppReview();
  }

  /// The app is in the foreground and no sheet, dialog or menu is open on
  /// the root navigator (pushed screens are fine).
  static bool appIsCalm() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return false;
    final navigator = navigatorKey.currentState;
    if (navigator == null) return false;
    Route<dynamic>? top;
    // Visits the top route only: returning true stops before any pop.
    navigator.popUntil((route) {
      top = route;
      return true;
    });
    return top is! PopupRoute;
  }

  /// No sheet, dialog or pushed screen over [context]'s screen.
  static bool nothingOnTop(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;
    final root = Navigator.maybeOf(context, rootNavigator: true);
    return root == null || !root.canPop();
  }
}
