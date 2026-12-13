import 'notification_entity.dart';

class NotificationPageResult {
  final List<AppNotificationEntity> items;
  final int unreadCount;
  final bool fromCache;

  const NotificationPageResult({
    required this.items,
    required this.unreadCount,
    this.fromCache = false,
  });
}
