import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/shared_preference_keys.dart';
import '../navigation/routes.dart';
import '../service_locator/init_service_locators.dart';
import 'app_analytics.dart';
import 'install_cohort.dart';

/// The two first-run flows. [wire] is the stored value and the
/// `first_run_flow` user property.
enum FirstRunFlow {
  /// The pages before Today: welcome, interests, notifications, widget.
  legacy('legacy'),

  /// Straight to Today's content; setup comes later as cards on Today
  /// (see FirstRunCards).
  contentFirst('content_first');

  final String wire;
  const FirstRunFlow(this.wire);

  static FirstRunFlow? parse(String? wire) {
    for (final f in values) {
      if (f.wire == wire) return f;
    }
    return null;
  }
}

/// Decides, once per install, which first-run flow it gets, and where the
/// tabs send a launch instead of Today.
///
/// A fresh install gets [FirstRunFlow.contentFirst]: Today is the first
/// screen after the splash. Anyone who had already seen (or started) the old
/// onboarding pages keeps [FirstRunFlow.legacy] and exactly the old
/// behaviour, including finishing those pages if they stopped halfway.
abstract final class FirstRun {
  static FirstRunFlow? _flow;
  static bool _reported = false;

  /// This run's flow, known once the router has resolved it (before any tab
  /// builds). Null before that.
  static FirstRunFlow? get current => _flow;

  /// Synchronous, for widgets: Today builds after the router's redirect.
  static bool get isContentFirst => _flow == FirstRunFlow.contentFirst;

  /// The stored flow says content first.
  static bool isContentFirstIn(SharedPreferences prefs) =>
      FirstRunFlow.parse(prefs.getString(kFirstRunFlowKey)) ==
      FirstRunFlow.contentFirst;

  /// The stored flow, else the one this install should get: legacy if it
  /// has been through the router's onboarding gate before (which sets
  /// [kOnboardingShownKey] the moment the welcome pages first show) or ran a
  /// version before 3.4.0; content first for a clean slate.
  static FirstRunFlow decide(SharedPreferences prefs) {
    final stored = FirstRunFlow.parse(prefs.getString(kFirstRunFlowKey));
    if (stored != null) return stored;
    final seenOnboarding = prefs.containsKey(kOnboardingShownKey);
    return seenOnboarding || InstallCohort.isExisting(prefs)
        ? FirstRunFlow.legacy
        : FirstRunFlow.contentFirst;
  }

  /// [decide]s, stores the answer if it isn't stored yet (it never changes
  /// after that) and sets the `first_run_flow` user property.
  static Future<FirstRunFlow> resolve(SharedPreferences prefs) async {
    final flow = decide(prefs);
    _flow = flow;
    if (prefs.getString(kFirstRunFlowKey) != flow.wire) {
      await prefs.setString(kFirstRunFlowKey, flow.wire);
    }
    _reportFlow(flow);
    return flow;
  }

  /// The old gates, in order: the welcome pages, the interest picker, the
  /// notification primer. Null once all three are done. No side effects.
  static String? legacyGate(SharedPreferences prefs) {
    if (!(prefs.getBool(kOnboardingShownKey) ?? false)) {
      return Routes.onboarding;
    }
    if (!(prefs.getBool(kHasSelectedInterestsKey) ?? false)) {
      return Routes.interests;
    }
    if (!(prefs.getBool(kHasSeenNotificationPrompt) ?? false)) {
      return Routes.notificationsOnboarding;
    }
    return null;
  }

  /// Where a launch into the tabs goes instead, or null for the tab asked
  /// for. Content first never redirects. Legacy behaves as before: the
  /// welcome pages are marked shown as soon as the router sends someone
  /// there, so they are never shown twice.
  static Future<String?> redirect(SharedPreferences prefs) async {
    final flow = await resolve(prefs);
    if (flow == FirstRunFlow.contentFirst) {
      // The welcome pages are retired for this install. Marked like the
      // legacy gate does, so code reading the key sees them as done.
      if (!(prefs.getBool(kOnboardingShownKey) ?? false)) {
        await prefs.setBool(kOnboardingShownKey, true);
      }
      return null;
    }
    final gate = legacyGate(prefs);
    if (gate == Routes.onboarding) {
      await prefs.setBool(kOnboardingShownKey, true);
    }
    return gate;
  }

  /// Once per run. Never throws.
  static void _reportFlow(FirstRunFlow flow) {
    if (_reported) return;
    _reported = true;
    try {
      if (!getIt.isRegistered<FirebaseAnalytics>()) return;
      getIt
          .get<FirebaseAnalytics>()
          .setUserProperty(name: 'first_run_flow', value: flow.wire)
          .catchError((Object e) => debugPrint('first_run_flow failed: $e'));
    } catch (e) {
      debugPrint('first_run_flow failed: $e');
    }
  }

  @visibleForTesting
  static void debugReset() {
    _flow = null;
    _reported = false;
  }
}

/// Time since main() started, for `first_content_shown`.
abstract final class AppLaunch {
  static final _clock = Stopwatch();

  /// Call first thing in main().
  static void mark() {
    if (!_clock.isRunning) _clock.start();
  }

  static int get elapsedMs => _clock.elapsedMilliseconds;
}

/// Where the first content on Today came from: today's quote fetched now
/// ('network') or saved earlier today ('cache'), a quote from the local
/// database ('cache'), or one bundled with the app ('seed').
abstract final class ContentSource {
  static const network = 'network';
  static const cache = 'cache';
  static const seed = 'seed';
}

/// `first_content_shown`, once per content-first install: the first frame
/// that shows Today with a real line on it.
abstract final class FirstContent {
  static bool _done = false;

  /// Logs after the current frame. Cheap to call on every build.
  static void reportAfterFrame(String source) {
    if (_done || !FirstRun.isContentFirst) return;
    _done = true;
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => unawaited(log(source, AppLaunch.elapsedMs)),
    );
  }

  /// Logs unless this install already has. Never throws.
  static Future<void> log(
    String source,
    int msSinceLaunch, {
    SharedPreferences? prefs,
  }) async {
    try {
      final p = prefs ?? await SharedPreferences.getInstance();
      if (p.getBool(kFirstContentLoggedKey) ?? false) return;
      await p.setBool(kFirstContentLoggedKey, true);
      logAppEvent('first_content_shown', {
        'ms_since_launch': msSinceLaunch,
        'source': source,
      });
    } catch (e) {
      debugPrint('first_content_shown failed: $e');
    }
  }

  @visibleForTesting
  static void debugReset() => _done = false;
}
