import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../network/api_client.dart';
import 'local_notification_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Notification messages are rendered by Android while the app is backgrounded.
  // Keep this handler intentionally free of business data and credentials.
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Firebase may already be initialized by the host process.
  }
}

/// FCM delivery channel for Android. Database polling remains the fallback/source of truth.
class FcmNotificationService {
  final ApiClient apiClient;
  final LocalNotificationService localNotifications;
  final ValueChanged<String>? onNotificationTap;

  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _messageSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  String? _registeredToken;
  bool _initialized = false;

  FcmNotificationService({
    required this.apiClient,
    required this.localNotifications,
    this.onNotificationTap,
  });

  Future<void> init({required bool hasSession}) async {
    if (kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android ||
        _initialized) {
      return;
    }

    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);

      _messageSubscription = FirebaseMessaging.onMessage.listen((message) {
        final notification = message.notification;
        if (notification == null) return;
        unawaited(() async {
          await localNotifications.showMessage(
            title: notification.title ?? 'Pemberitahuan SIMPRO',
            body: notification.body ?? 'Ada pembaruan terbaru.',
            payload: _routeFromData(message.data),
          );
          await localNotifications.rememberNotification(
            '${message.data['notification_id'] ?? ''}',
          );
        }());
      });
      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
        _handleOpenedMessage,
      );
      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) _handleOpenedMessage(initialMessage);
      _tokenSubscription = messaging.onTokenRefresh.listen((token) {
        unawaited(_registerToken(token));
      });
      _initialized = true;

      if (hasSession) {
        await registerCurrentToken();
      }
    } catch (_) {
      // FCM is optional. Polling/local notifications continue to operate.
    }
  }

  Future<void> registerCurrentToken() async {
    if (!_initialized) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.trim().isNotEmpty) await _registerToken(token);
    } catch (_) {}
  }

  Future<void> _registerToken(String token) async {
    final clean = token.trim();
    if (clean.isEmpty || clean == _registeredToken) return;
    try {
      await apiClient.post(
        '/notifications/devices',
        body: {'token': clean, 'platform': 'android', 'app_version': '1.0.0'},
      );
      _registeredToken = clean;
    } catch (_) {
      // A later refresh/retry or the polling fallback will recover this state.
    }
  }

  Future<void> unregisterCurrentToken() async {
    final token = _registeredToken;
    if (token == null || token.isEmpty) return;
    try {
      await apiClient.delete(
        '/notifications/devices/current',
        body: {'token': token},
      );
    } catch (_) {}
    _registeredToken = null;
  }

  void _handleOpenedMessage(RemoteMessage message) {
    final route = _routeFromData(message.data);
    if (route.isEmpty) return;
    onNotificationTap?.call(route);
  }

  String _routeFromData(Map<String, dynamic> data) {
    final url = '${data['url'] ?? ''}'.trim();
    if (url.isEmpty) return '/notifications';
    if (url.contains('/material-requests')) return '/material-requests';
    if (url.contains('/site-surveys')) return '/surveys';
    if (url.contains('/equipments')) return '/equipments';
    if (url.contains('/invoices')) return '/invoices';
    if (url.contains('/finance')) return '/finance';
    if (url.contains('/projects/')) return url;
    return '/notifications';
  }

  Future<void> dispose() async {
    await _tokenSubscription?.cancel();
    await _messageSubscription?.cancel();
    await _openedSubscription?.cancel();
    _tokenSubscription = null;
    _messageSubscription = null;
    _openedSubscription = null;
  }
}
