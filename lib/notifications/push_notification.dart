import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:async_queue/async_queue.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:go_router/go_router.dart';
import 'package:quotely_flutter_app/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase_options.dart';
import '../navigation/app_navigation.dart';
import '../service_locator/init_service_locators.dart';
import '../services/app_analytics.dart';
import '../services/notification_policy.dart';
import 'daily_quote.dart';

@pragma('vm:entry-point')
class PushNotifications {
  static final _firebaseMessaging = FirebaseMessaging.instance;
  static final _flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  /// The Android channel every Quotely notification posts to.
  static const String channelId = 'quotely_notification_channel';
  static final AsyncQueue asyncQueue = AsyncQueue();

  // Main initialization
  static Future<void> init() async {
    try {
      // Quote of the day is scheduled on the device, at the user's morning
      // (see NotificationService.subscribeToTopic).
      NotificationService.defaultDailyQuote = DailyQuote.sync;

      // 1. Setup notification channel (Android)
      // await _createNotificationChannel();
      asyncQueue.addJob(
        (_) => Future.delayed(
          const Duration(milliseconds: 200),
          () => _createNotificationChannel(),
        ),
      );

      // 2. Permission is now requested by the dedicated notifications
      // onboarding screen (NotificationsOnboardingScreen), shown after the
      // interest picker — see PushNotifications.requestPermissions(). It's
      // deliberately NOT queued here so Home no longer triggers the OS prompt.

      // 3. Initialize local notifications
      // await _initializeLocalNotifications();
      asyncQueue.addJob(
        (_) => Future.delayed(
          const Duration(milliseconds: 600),
          () => _initializeLocalNotifications(),
        ),
      );

      // 4. Setup FCM token and listeners
      // await _setupFcmServices();
      asyncQueue.addJob(
        (_) => Future.delayed(
          const Duration(milliseconds: 800),
          () => _setupFcmServices(),
        ),
      );

      // 5. Handle initial message (app launched from terminated state)
      // await _handleInitialMessage();
      asyncQueue.addJob(
        (_) => Future.delayed(
          const Duration(milliseconds: 1000),
          () => _handleInitialMessage(),
        ),
      );

      // 6. Subscribe to topics (once)
      // await _subscribeToTopics();
      asyncQueue.addJob(
        (_) => Future.delayed(const Duration(milliseconds: 1200), _onLaunch),
      );
    } catch (e) {
      debugPrint('PushNotifications initialization failed: $e');
    }
  }

  static AppLifecycleListener? _lifecycle;

  /// Launch: the one-time calm migration, then the usual subscriptions
  /// (which also schedule the daily quote), then the app counts as opened.
  static Future<void> _onLaunch() async {
    try {
      final service = NotificationService();
      final prefs = await SharedPreferences.getInstance();
      await CalmMigration.run(prefs, service);
      await service.initializeNotificationPreferencesOnce();
      await PushBackoff.recordOpen(prefs);
      await NotifProfile.report();
    } catch (e) {
      debugPrint('Notification launch setup failed: $e');
    }
    _lifecycle ??= AppLifecycleListener(onResume: () => unawaited(_onResume()));
  }

  /// Back in the app: it counts as opened (the background handler may have
  /// written prefs meanwhile, so they are re-read), and a daily-quote queue
  /// older than a few hours rolls forward.
  static Future<void> _onResume() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      await PushBackoff.recordOpen(prefs);
      if (DailyQuote.isStale(prefs)) {
        await NotificationService().syncDailyQuote();
      }
      await NotifProfile.report();
    } catch (e) {
      debugPrint('Notification resume failed: $e');
    }
  }

  // Notification Channel Setup (Android)
  static Future<void> _createNotificationChannel() async {
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      channelId,
      'Quotely Notifications',
      description: 'Notifications for new releases and updates.',
      importance: Importance.max,
    );

    await _flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);
  }

  // Permission Handling. Public so the notifications onboarding screen can
  // trigger the OS permission prompt when the user taps "Allow notifications".
  static Future<void> requestPermissions() async {
    await _firebaseMessaging.requestPermission(
      alert: true,
      announcement: true,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    await _firebaseMessaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  // Local Notifications Initialization
  static Future<void> _initializeLocalNotifications() async {
    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@drawable/ic_notification');
    // The Darwin defaults request alert/badge/sound permission on initialize,
    // which raised the iOS prompt at every launch even after "Not now" in
    // onboarding. Permission is only asked for in requestPermissions().
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        );

    const InitializationSettings initializationSettings =
        InitializationSettings(android: androidSettings, iOS: iosSettings);

    await _flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    // A local notification (the daily quote) that launched the app from
    // terminated reaches no callback above; open its route here, once the
    // first screen is up.
    try {
      final launch = await _flutterLocalNotificationsPlugin
          .getNotificationAppLaunchDetails();
      final response = launch?.notificationResponse;
      if ((launch?.didNotificationLaunchApp ?? false) && response != null) {
        _onNotificationTap(response, state: 'launch');
      }
    } catch (e) {
      debugPrint('Notification launch details failed: $e');
    }
  }

  // FCM Services Setup
  static Future<void> _setupFcmServices() async {
    // Get and log FCM token
    await getFCMToken();

    // Setup message handlers
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessageTap);
    FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundMessage);
  }

  // Handle initial message (app launched from terminated state)
  static Future<void> _handleInitialMessage() async {
    final RemoteMessage? message = await _firebaseMessaging.getInitialMessage();
    if (message != null) {
      debugPrint("Launched from terminated state");
      _handleNotificationTap(
        message.data,
        kind: NotificationKind.of(from: message.from, data: message.data),
        origin: 'push',
        state: 'launch',
      );
    }
  }

  // Topic Subscription
  // static Future<void> _subscribeToTopics() async {
  //   final preferences = await SharedPreferences.getInstance();
  //   final isAlreadySubscribed =
  //       preferences.getBool(_initialSubscriptionKey) ?? false;

  //   if (!isAlreadySubscribed) {
  //     await _firebaseMessaging.subscribeToTopic('all');
  //     await preferences.setBool(_initialSubscriptionKey, true);
  //     debugPrint('Subscribed to "all" topic');
  //   }
  // }

  // FCM Token Handling
  static Future<String?> getFCMToken({int maxRetries = 3}) async {
    try {
      // On iOS, the FCM token requires an APNs token, which arrives
      // asynchronously after launch (and usually never on simulators).
      // Wait for it instead of letting getToken() throw.
      if (Platform.isIOS) {
        final apnsToken = await _firebaseMessaging.getAPNSToken();
        if (apnsToken == null) {
          if (maxRetries > 0) {
            await Future.delayed(const Duration(seconds: 10));
            return await getFCMToken(maxRetries: maxRetries - 1);
          }
          debugPrint(
            'APNs token unavailable (simulator?), skipping FCM token.',
          );
          return null;
        }
      }
      // firebase_messaging 17 deprecates getToken() in favour of register()
      // and onRegistered, which hand back a Firebase Installation ID for
      // direct-send messaging. That is a different identity from the FCM
      // registration token, and Quotely delivers through topics, so keep the
      // token call (still supported) until a deliberate FID migration.
      // ignore: deprecated_member_use
      final token = await _firebaseMessaging.getToken();
      if (kDebugMode && token != null) {
        debugPrint("Firebase FCM Token: $token");
      }
      return token;
    } catch (e) {
      debugPrint("Failed to get FCM token: $e");
      if (maxRetries > 0) {
        await Future.delayed(const Duration(seconds: 10));
        return getFCMToken(maxRetries: maxRetries - 1);
      }
      return null;
    }
  }

  // Notification Display
  static Future<void> showSimpleNotification({
    required String title,
    required String body,
    required String payload,
  }) async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          channelId,
          'Quotely Notifications',
          channelDescription: 'Notifications for new releases and updates.',
          importance: Importance.max,
          priority: Priority.max,
          // White silhouette small icon + brand accent (terracotta).
          icon: '@drawable/ic_notification',
          color: Color(0xFFA5492B), // QBrand.accent
        );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    final notificationId = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await _flutterLocalNotificationsPlugin.show(
      id: notificationId,
      title: title,
      body: body,
      notificationDetails: notificationDetails,
      payload: payload,
    );
  }

  // Message Handlers
  static Future<void> _handleForegroundMessage(RemoteMessage message) async {
    debugPrint("Foreground message received");
    // Quiet hours are enforced on-device for foreground delivery.
    if (await NotificationService.isQuietNow()) return;
    if (message.notification != null) {
      await showSimpleNotification(
        title: message.notification!.title!,
        body: message.notification!.body!,
        // The kind travels with the tap, which no longer knows the topic.
        payload: jsonEncode({
          ...message.data,
          'kind': NotificationKind.of(from: message.from, data: message.data),
          'origin': 'push',
        }),
      );
    }
  }

  static void _handleBackgroundMessageTap(RemoteMessage message) {
    debugPrint("Background notification tapped");
    _handleNotificationTap(
      message.data,
      kind: NotificationKind.of(from: message.from, data: message.data),
      origin: 'push',
      state: 'background',
    );
  }

  /// A push arrived while the app was in the background or closed (on
  /// Android every notification message comes through here; on iOS only
  /// content-available ones). It counts toward [PushBackoff]; the push that
  /// crosses the line switches the extra kinds off right here, since
  /// someone who ignores notifications may not open the app again.
  @pragma('vm:entry-point')
  static Future<void> _firebaseBackgroundMessage(RemoteMessage? message) async {
    if (message?.notification == null) return;
    debugPrint("Background notification received");
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      if (!await PushBackoff.recordIgnored(prefs)) return;
      // A background isolate starts with nothing set up.
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      if (!getIt.isRegistered<FirebaseAnalytics>()) {
        getIt.registerSingleton<FirebaseAnalytics>(FirebaseAnalytics.instance);
      }
      await PushBackoff.apply(prefs, NotificationService());
      await NotifProfile.report();
    } catch (e) {
      debugPrint('Push backoff failed: $e');
    }
  }

  // Notification Tap Handler: local notifications, which are the daily
  // quote and pushes shown while the app was in the foreground.
  static void _onNotificationTap(
    NotificationResponse response, {
    String state = 'foreground',
  }) {
    if (response.payload != null) {
      try {
        final data = Map<String, dynamic>.from(
          jsonDecode(response.payload!) as Map,
        );
        final kind = NotificationKind.of(data: data);
        _handleNotificationTap(
          data,
          kind: kind,
          origin:
              data['origin']?.toString() ??
              (kind == NotificationKind.qotdLocal ? 'local' : 'push'),
          state: state,
        );
      } catch (e) {
        debugPrint("Error parsing notification payload: $e");
      }
    }
  }

  /// Logs the open (`notif_open`: Firebase reserves `notification_open` for
  /// its own automatic event, which only covers FCM pushes) and opens the
  /// route. Right after a cold launch the router may not be up yet, so it
  /// waits for it a little.
  static Future<void> _handleNotificationTap(
    Map<String, dynamic> data, {
    required String kind,
    required String origin,
    required String state,
  }) async {
    logAppEvent('notif_open', {
      'kind': kind,
      'origin': origin,
      'state': state,
      if (data['source'] != null) 'source': data['source'].toString(),
    });

    // Check if routeName exists and is a non-empty string
    final routeName = data['routeName']?.toString();
    if (routeName == null || routeName.isEmpty) {
      debugPrint('No valid routeName found in notification data: $data');
      return;
    }

    var context = AppNavigation.rootNavigatorKey.currentContext;
    for (var i = 0; context == null && i < 10; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      context = AppNavigation.rootNavigatorKey.currentContext;
    }
    if (context == null || !context.mounted) {
      debugPrint('No context available for navigation');
      return;
    }

    try {
      // Use GoRouter to navigate to the specified route
      debugPrint('Navigating to route: $routeName');
      GoRouter.of(context).push(routeName);
    } catch (e) {
      debugPrint('Failed to navigate to route $routeName: $e');
      debugPrint('Full notification data: $data');
    }
  }
}
