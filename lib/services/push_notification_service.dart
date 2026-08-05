import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../controllers/notification_controller.dart';
import '../firebase_options.dart';
import '../presentation/screens/notifications.dart';
import '../repositories/device_token_repository.dart';

/// Runs in a separate isolate when a push arrives while the app is fully
/// backgrounded/terminated. Must be a top-level function.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

/// Wraps Firebase Cloud Messaging setup. Every call is defensive: until the
/// app has real Firebase config files (google-services.json /
/// GoogleService-Info.plist) wired in, initialization simply fails, is
/// caught, and the rest of the app keeps working with push silently
/// disabled — only the in-app notification center is active.
class PushNotificationService {
  PushNotificationService._internal();

  static final PushNotificationService instance =
      PushNotificationService._internal();

  final DeviceTokenRepository _deviceTokenRepo = DeviceTokenRepository();

  bool _initialized = false;
  bool _firebaseAvailable = false;
  GlobalKey<NavigatorState>? _navigatorKey;

  Future<void> initialize(GlobalKey<NavigatorState> navigatorKey) async {
    if (_initialized) return;
    _initialized = true;
    _navigatorKey = navigatorKey;

    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      _firebaseAvailable = true;
    } catch (e) {
      debugPrint(
        'Firebase is not configured yet — push notifications disabled: $e',
      );
      return;
    }

    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await registerTokenForCurrentUser();
    messaging.onTokenRefresh.listen((_) => registerTokenForCurrentUser());

    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen(
      (_) => _openNotificationsPage(),
    );

    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      _openNotificationsPage();
    }
  }

  /// Safe to call any time (e.g. right after login) — no-ops if Firebase
  /// isn't configured or no user is signed in yet.
  Future<void> registerTokenForCurrentUser() async {
    if (!_firebaseAvailable) return;

    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;

      await _deviceTokenRepo.upsertToken(
        userId: userId,
        token: token,
        platform: _platformName(),
      );
    } catch (e) {
      debugPrint('Register device token error: $e');
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    // TODO: re-add a visible foreground banner via flutter_local_notifications
    // once Android's core library desugaring is enabled; for now this just
    // refreshes the in-app notification center/badge.
    NotificationController.instance.load();
  }

  void _openNotificationsPage() {
    NotificationController.instance.load();
    _navigatorKey?.currentState?.push(
      MaterialPageRoute(builder: (_) => const NotificationsPage()),
    );
  }

  String _platformName() {
    if (kIsWeb) return 'web';
    if (Platform.isIOS) return 'ios';
    return 'android';
  }
}
