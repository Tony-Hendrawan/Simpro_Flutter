import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../domain/entities/notification_entity.dart';
import '../../domain/entities/notification_page_result.dart' as domain;
import '../../domain/repositories/notification_repository_contract.dart';

typedef NotificationPageResult = domain.NotificationPageResult;

class NotificationRepository implements NotificationRepositoryContract {
  String get _cacheKey {
    final userId = AppServices.isInitialized
        ? AppServices.instance.currentUser?.id
        : null;
    return 'notifications.list.${userId ?? 'guest'}';
  }

  @override
  Future<NotificationPageResult> fetchNotifications({
    bool unreadOnly = false,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    try {
      final res = await services.apiClient.get(
        '/notifications',
        query: {if (unreadOnly) 'unread_only': 1, 'per_page': 30},
      );
      final items = res.dataList
          .whereType<Map>()
          .map(
            (e) => AppNotificationEntity.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
      final unreadCount =
          (res.meta?['unread_count'] as num?)?.toInt() ??
          items.where((i) => !i.isRead).length;

      if (!unreadOnly) {
        await services.db.writeCache(_cacheKey, {
          'items': items.map((e) => e.toJson()).toList(),
          'unread_count': unreadCount,
        });
      }
      return NotificationPageResult(items: items, unreadCount: unreadCount);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await _readCache(unreadOnly: unreadOnly);
        if (cached != null) return cached;
      }
      rethrow;
    }
  }

  Future<NotificationPageResult?> _readCache({bool unreadOnly = false}) async {
    if (!AppServices.isInitialized) return null;
    final map = await AppServices.instance.db.readCacheMap(_cacheKey);
    if (map == null) return null;
    final rawList = map['items'] as List? ?? const [];
    var items = rawList
        .whereType<Map>()
        .map(
          (e) => AppNotificationEntity.fromJson(Map<String, dynamic>.from(e)),
        )
        .toList();
    if (unreadOnly) {
      items = items.where((i) => !i.isRead).toList();
    }
    return NotificationPageResult(
      items: items,
      unreadCount: (map['unread_count'] as num?)?.toInt() ?? 0,
      fromCache: true,
    );
  }

  @override
  Future<int> unreadCount() async {
    if (!AppServices.isInitialized) return 0;
    try {
      final res = await AppServices.instance.apiClient.get(
        '/notifications/unread-count',
      );
      return (res.dataMap['unread_count'] as num?)?.toInt() ?? 0;
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await _readCache();
        return cached?.unreadCount ?? 0;
      }
      return 0;
    } catch (_) {
      final cached = await _readCache();
      return cached?.unreadCount ?? 0;
    }
  }

  @override
  Future<int?> markAsRead(String id) async {
    if (!AppServices.isInitialized) return null;
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'notification.read',
      entityType: 'notification',
      operation: 'update',
      serverEntityId: id,
      label: 'Tandai notifikasi telah dibaca',
      method: 'POST',
      path: '/notifications/$id/read',
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    await _syncCacheMarkAsRead(id: id);
    return null;
  }

  @override
  Future<int> markAllAsRead() async {
    if (!AppServices.isInitialized) return 0;
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'notification.read_all',
      entityType: 'notification',
      operation: 'update',
      label: 'Tandai semua notifikasi telah dibaca',
      method: 'POST',
      path: '/notifications/mark-all-read',
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    await _syncCacheMarkAllRead(unreadCount: 0);
    return 0;
  }

  Future<void> _syncCacheMarkAsRead({
    required String id,
    int? unreadCountOverride,
  }) async {
    if (!AppServices.isInitialized) return;
    final cached = await _readCache();
    if (cached == null) return;
    var changed = false;
    final updatedItems = cached.items.map((item) {
      if (item.id == id && !item.isRead) {
        changed = true;
        return item.copyWith(isRead: true);
      }
      return item;
    }).toList();
    final computedUnread =
        unreadCountOverride ??
        (changed
            ? (cached.unreadCount - 1).clamp(0, updatedItems.length)
            : cached.unreadCount);
    await AppServices.instance.db.writeCache(_cacheKey, {
      'items': updatedItems.map((e) => e.toJson()).toList(),
      'unread_count': computedUnread,
    });
  }

  Future<void> _syncCacheMarkAllRead({required int unreadCount}) async {
    if (!AppServices.isInitialized) return;
    final cached = await _readCache();
    if (cached == null) return;
    final updatedItems = cached.items
        .map((item) => item.copyWith(isRead: true))
        .toList();
    await AppServices.instance.db.writeCache(_cacheKey, {
      'items': updatedItems.map((e) => e.toJson()).toList(),
      'unread_count': unreadCount,
    });
  }
}
