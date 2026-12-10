import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/appearance_screen.dart';
import '../screens/author_detail_screen.dart';
import '../screens/debug_components_screen.dart';
import '../screens/interests_screen.dart';
import '../screens/notifications_onboarding_screen.dart';
import '../screens/offline_library_screen.dart';
import '../screens/onboarding_screen.dart';
import '../screens/past_messages_screen.dart';
import '../screens/search_screen.dart';
import '../screens/series_entry_screen.dart';
import '../screens/series_past_screen.dart';
import '../screens/settings_notification_screen.dart';
import '../screens/support_us_screen.dart';
import '../screens/tab_screens/facts_screen.dart';
import '../screens/tab_screens/home_screen.dart';
import '../screens/tab_screens/people_screen.dart';
import '../screens/tab_screens/saved_screen.dart';
import '../screens/tab_screens/scenes_screen.dart';
import '../screens/title_detail_screen.dart';
import '../screens/widget_onboarding_screen.dart';
import '../screens/you_screen.dart';
import '../constants/series.dart';
import '../services/first_run.dart';
import '../services/first_run_cards.dart';
import '../services/starter_path.dart';
import 'bottom-navigation/bottom_navigation_layout.dart';
import 'routes.dart';
import 'screen_tracking.dart';

class AppNavigation {
  AppNavigation._();

  static String initial = Routes.today;

  static final rootNavigatorKey = GlobalKey<NavigatorState>();
  static final _shellToday = GlobalKey<NavigatorState>(debugLabel: 'today');
  static final _shellScenes = GlobalKey<NavigatorState>(debugLabel: 'scenes');
  static final _shellSaved = GlobalKey<NavigatorState>(debugLabel: 'saved');
  static final _shellPeople = GlobalKey<NavigatorState>(debugLabel: 'people');
  static final _shellFacts = GlobalKey<NavigatorState>(debugLabel: 'facts');

  /// [name] is also the screen name analytics records (ScreenViewObserver).
  static GoRoute _pushed(
    String name,
    String path,
    Widget Function(GoRouterState) build,
  ) => GoRoute(
    parentNavigatorKey: rootNavigatorKey,
    name: name,
    path: path,
    builder: (context, state) => build(state),
  );

  // Tab pages live in branch navigators the observer doesn't see; the
  // TabScreenViewTracker around the shell logs them instead.
  static GoRoute _tab(String name, String path, Widget child) => GoRoute(
    name: name,
    path: path,
    pageBuilder: (context, state) =>
        NoTransitionPage(key: state.pageKey, child: child),
  );

  static final GoRouter router = GoRouter(
    initialLocation: initial,
    debugLogDiagnostics: kDebugMode,
    navigatorKey: rootNavigatorKey,
    // screen_view for pushed routes, named by their GoRoute name.
    observers: [ScreenViewObserver()],
    // Old paths (still sent by notifications) land on their new homes.
    redirect: (context, state) {
      final target = kLegacyRedirects[state.uri.path];
      if (target == null) return null;
      final extra = state.uri.queryParameters;
      if (extra.isEmpty) return target;
      final uri = Uri.parse(target);
      return uri
          .replace(queryParameters: {...uri.queryParameters, ...extra})
          .toString();
    },
    routes: [
      _pushed(
        ScreenNames.onboarding,
        Routes.onboarding,
        (s) => OnboardingScreen(key: s.pageKey),
      ),
      _pushed(
        ScreenNames.interests,
        Routes.interests,
        (s) => InterestsScreen(key: s.pageKey, isEditing: s.extra == true),
      ),
      _pushed(
        ScreenNames.notificationsOnboarding,
        Routes.notificationsOnboarding,
        (s) => NotificationsOnboardingScreen(
          key: s.pageKey,
          standalone: s.extra == true,
        ),
      ),
      _pushed(
        ScreenNames.widgetOnboarding,
        Routes.widgetOnboarding,
        (s) =>
            WidgetOnboardingScreen(key: s.pageKey, standalone: s.extra == true),
      ),

      StatefulShellRoute.indexedStack(
        redirect: (context, state) async {
          // Listening before any tab logs its screen view.
          await StarterPath.instance.start();
          final preferences = await SharedPreferences.getInstance();
          // New installs go straight to Today (content first); installs
          // that met the onboarding pages keep them. See FirstRun.
          final target = await FirstRun.redirect(preferences);
          await FirstRunCards.instance.start();
          return target;
        },
        builder: (context, state, navigationShell) => TabScreenViewTracker(
          index: navigationShell.currentIndex,
          child: BottomNavigationLayout(navigationShell: navigationShell),
        ),
        branches: [
          StatefulShellBranch(
            navigatorKey: _shellToday,
            routes: [_tab(ScreenNames.today, Routes.today, const HomeScreen())],
          ),
          StatefulShellBranch(
            navigatorKey: _shellScenes,
            routes: [
              _tab(ScreenNames.scenes, Routes.scenes, const ScenesScreen()),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellSaved,
            routes: [
              _tab(ScreenNames.saved, Routes.saved, const SavedScreen()),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellPeople,
            routes: [
              _tab(ScreenNames.people, Routes.people, const PeopleScreen()),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellFacts,
            routes: [
              _tab(ScreenNames.facts, Routes.facts, const FactsScreen()),
            ],
          ),
        ],
      ),

      _pushed(ScreenNames.you, Routes.you, (s) => YouScreen(key: s.pageKey)),
      _pushed(
        ScreenNames.appearance,
        Routes.appearance,
        (s) => AppearanceScreen(key: s.pageKey),
      ),
      _pushed(
        ScreenNames.notificationSettings,
        Routes.notifications,
        (s) => SettingsNotificationScreen(key: s.pageKey),
      ),
      _pushed(
        ScreenNames.offlineLibrary,
        Routes.offlineLibrary,
        (s) => OfflineLibraryScreen(key: s.pageKey),
      ),
      _pushed(
        ScreenNames.support,
        Routes.support,
        (s) => SupportUsScreen(key: s.pageKey),
      ),
      _pushed(
        ScreenNames.pastMessages,
        Routes.pastMessages,
        (s) => PastMessagesScreen(
          key: s.pageKey,
          initialKind: PastKind.parse(s.uri.queryParameters['type']),
          initialSeries: seriesByKey(s.uri.queryParameters['type']),
          highlightLatest: s.uri.queryParameters['latest'] == '1',
          highlightId: s.uri.queryParameters['highlight'],
        ),
      ),
      _pushed(
        ScreenNames.titleDetail,
        '${Routes.titleBase}/:id',
        (s) => TitleDetailScreen(
          key: s.pageKey,
          titleId: s.pathParameters['id']!,
          focusQuoteId: s.uri.queryParameters['quote'],
          focusCharacterId: s.uri.queryParameters['character'],
        ),
      ),
      _pushed(
        ScreenNames.authorDetail,
        '${Routes.authorBase}/:authorSlug',
        (s) => AuthorDetailScreen(
          key: s.pageKey,
          authorSlug: s.pathParameters['authorSlug']!,
        ),
      ),
      // Weekly series: the past list first, so "past" isn't read as a key.
      _pushed(
        ScreenNames.seriesPast,
        '${Routes.seriesBase}/:seriesKey/past',
        (s) => SeriesPastScreen(
          key: s.pageKey,
          seriesKey: s.pathParameters['seriesKey']!,
          source: s.uri.queryParameters['from'] ?? 'link',
        ),
      ),
      _pushed(
        ScreenNames.seriesEntryById,
        '${Routes.seriesBase}/:seriesKey/entry/:entryId',
        (s) => SeriesEntryScreen(
          key: s.pageKey,
          seriesKey: s.pathParameters['seriesKey']!,
          entryId: s.pathParameters['entryId'],
          source: s.uri.queryParameters['from'] ?? 'link',
        ),
      ),
      _pushed(
        ScreenNames.seriesEntry,
        '${Routes.seriesBase}/:seriesKey',
        (s) => SeriesEntryScreen(
          key: s.pageKey,
          seriesKey: s.pathParameters['seriesKey']!,
          source: s.uri.queryParameters['from'] ?? 'link',
        ),
      ),
      _pushed(
        ScreenNames.search,
        Routes.search,
        (s) => SearchScreen(key: s.pageKey),
      ),
      // Component gallery: debug builds only, so it can't ship.
      if (kDebugMode)
        _pushed(
          ScreenNames.debugComponents,
          Routes.debugComponents,
          (s) => DebugComponentsScreen(key: s.pageKey),
        ),
    ],
  );
}
