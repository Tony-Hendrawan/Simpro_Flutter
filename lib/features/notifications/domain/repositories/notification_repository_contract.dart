import '../entities/notification_page_result.dart';

abstract interface class NotificationRepositoryContract {
  Future<NotificationPageResult> fetchNotifications({bool unreadOnly = false});

  Future<int> unreadCount();

  Future<int?> markAsRead(String id);

  Future<int> markAllAsRead();
}
