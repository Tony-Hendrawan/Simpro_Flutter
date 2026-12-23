import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../db/app_database.dart';
import '../network/api_client.dart';
import '../network/connectivity_service.dart';

/// Layanan polling & tampilan notifikasi sistem (heads-up di layar HP)
/// untuk pembaruan status survei (Mulai Tinjau / Diterima / Ditolak) serta notifikasi baru lainnya.
class LocalNotificationService {
  static const String _androidChannelId = 'simpro_survey_updates';
  static const String _androidChannelName = 'Pembaruan Survei & Sistem';
  static const String _androidChannelDesc =
      'Notifikasi saat pengajuan survei ditinjau, diterima, atau ditolak';
  static const int _maxTrackedIds = 80;

  final AppDatabase db;
  final ApiClient apiClient;
  final ConnectivityService connectivity;
  final Future<bool> Function() canCheck;
  final String Function()? currentUserKey;
  final ValueChanged<String?>? onNotificationTap;
  final ValueChanged<int>? onUnreadCountChanged;
  final bool enableSystemNotifications;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  Timer? _foregroundTimer;
  bool _pluginReady = false;
  bool _checking = false;

  LocalNotificationService({
    required this.db,
    required this.apiClient,
    required this.connectivity,
    required this.canCheck,
    this.currentUserKey,
    this.onNotificationTap,
    this.onUnreadCountChanged,
    this.enableSystemNotifications = true,
  });

  bool get _supportsSystemNotifications =>
      enableSystemNotifications &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> init({bool startForegroundPolling = true}) async {
    if (_supportsSystemNotifications && !_pluginReady) {
      try {
        const androidSettings = AndroidInitializationSettings(
          '@mipmap/ic_launcher',
        );
        const darwinSettings = DarwinInitializationSettings();
        const settings = InitializationSettings(
          android: androidSettings,
          iOS: darwinSettings,
        );
        await _plugin.initialize(
          settings: settings,
          onDidReceiveNotificationResponse: (response) {
            onNotificationTap?.call(response.payload);
          },
        );
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        await androidPlugin?.createNotificationChannel(
          const AndroidNotificationChannel(
            _androidChannelId,
            _androidChannelName,
            description: _androidChannelDesc,
            importance: Importance.max,
          ),
        );
        await androidPlugin?.requestNotificationsPermission();
        _pluginReady = true;
      } catch (_) {
        _pluginReady = false;
      }
    }

    if (startForegroundPolling) {
      _foregroundTimer?.cancel();
      _foregroundTimer = Timer.periodic(
        const Duration(seconds: 25),
        (_) => unawaited(checkAndNotifyUnread()),
      );
    }
  }

  Future<void> checkAndNotifyUnread() async {
    if (_checking) return;
    if (!await canCheck()) return;
    if (!connectivity.isOnline) return;

    _checking = true;
    try {
      final res = await apiClient.get(
        '/notifications',
        query: {'unread_only': 1, 'per_page': 10},
      );
      final unreadCount =
          (res.meta?['unread_count'] as num?)?.toInt() ?? res.dataList.length;
      onUnreadCountChanged?.call(unreadCount);

      final items = res.dataList.whereType<Map>().toList();
      if (items.isEmpty) return;

      final userSuffix = currentUserKey?.call() ?? 'default';
      final cacheKey = 'notifications.shown_ids.$userSuffix';
      final cached = await db.readCacheMap(cacheKey);
      final seenIds = ((cached?['ids'] as List?) ?? const [])
          .map((e) => '$e')
          .toList();
      final seenSet = seenIds.toSet();

      var updated = false;
      for (final raw in items) {
        final id = '${raw['id'] ?? ''}'.trim();
        if (id.isEmpty || seenSet.contains(id)) continue;

        seenSet.add(id);
        seenIds.add(id);
        updated = true;

        final title = '${raw['title'] ?? 'Pemberitahuan SIMPRO'}'.trim();
        final body = '${raw['message'] ?? ''}'.trim();
        final targetType = '${raw['target_type'] ?? ''}'.trim();
        final targetId = (raw['target_id'] as num?)?.toInt();

        await _showHeadsUp(
          notificationId: id.hashCode & 0x7fffffff,
          title: title.isEmpty ? 'Pemberitahuan SIMPRO' : title,
          body: body.isEmpty ? 'Ada pembaruan status terbaru.' : body,
          payload: _routeForNotification(
            targetType: targetType,
            targetId: targetId,
          ),
        );
      }

      if (updated) {
        final trimmed = seenIds.length > _maxTrackedIds
            ? seenIds.sublist(seenIds.length - _maxTrackedIds)
            : seenIds;
        await db.writeCache(cacheKey, {'ids': trimmed});
      }
    } catch (_) {
      // Abaikan kegagalan jaringan sementara; akan dicoba pada siklus berikutnya.
    } finally {
      _checking = false;
    }
  }

  String _routeForNotification({required String targetType, int? targetId}) {
    switch (targetType) {
      case 'site_survey':
        return '/surveys';
      case 'material_request':
        return '/material-requests';
      case 'equipment':
        return '/equipments';
      case 'invoice':
        return '/invoices';
      case 'finance_transaction':
        return '/finance';
      case 'project':
        return targetId == null ? '/projects' : '/projects/$targetId';
      default:
        return '/notifications';
    }
  }

  Future<void> rememberNotification(String id) async {
    final cleanId = id.trim();
    if (cleanId.isEmpty) return;
    final userSuffix = currentUserKey?.call() ?? 'default';
    final cacheKey = 'notifications.shown_ids.$userSuffix';
    final cached = await db.readCacheMap(cacheKey);
    final ids = ((cached?['ids'] as List?) ?? const [])
        .map((e) => '$e')
        .where((e) => e.isNotEmpty)
        .toList();
    if (ids.contains(cleanId)) return;
    ids.add(cleanId);
    final trimmed = ids.length > _maxTrackedIds
        ? ids.sublist(ids.length - _maxTrackedIds)
        : ids;
    await db.writeCache(cacheKey, {'ids': trimmed});
  }

  Future<void> showMessage({
    required String title,
    required String body,
    String? payload,
  }) async {
    await _showHeadsUp(
      notificationId: DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
      title: title,
      body: body,
      payload: payload,
    );
  }

  Future<void> _showHeadsUp({
    required int notificationId,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_supportsSystemNotifications || !_pluginReady) return;
    try {
      await _plugin.show(
        id: notificationId,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _androidChannelId,
            _androidChannelName,
            channelDescription: _androidChannelDesc,
            importance: Importance.max,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: payload,
      );
    } catch (_) {}
  }

  void dispose() {
    _foregroundTimer?.cancel();
    _foregroundTimer = null;
  }
}
