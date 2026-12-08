import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/features/notifications/domain/entities/notification_entity.dart';
import 'package:simpro/features/notifications/domain/entities/notification_page_result.dart';
import 'package:simpro/features/notifications/domain/repositories/notification_repository_contract.dart';
import 'package:simpro/features/notifications/domain/use_cases/get_notifications_use_case.dart';
import 'package:simpro/features/notifications/domain/use_cases/mark_all_notifications_read_use_case.dart';
import 'package:simpro/features/notifications/domain/use_cases/mark_notification_read_use_case.dart';
import 'package:simpro/features/notifications/presentation/blocs/notifications_bloc.dart';

class _FailingNotificationRepository implements NotificationRepositoryContract {
  @override
  Future<NotificationPageResult> fetchNotifications({
    bool unreadOnly = false,
  }) async {
    final item = AppNotificationEntity(
      id: 'n1',
      type: 'project',
      title: 'Proyek diperbarui',
      message: 'Ada pembaruan.',
      isRead: false,
      timeAgo: 'Baru saja',
    );
    return NotificationPageResult(items: [item], unreadCount: 1);
  }

  @override
  Future<int?> markAsRead(String id) async {
    throw StateError('Gagal memperbarui notifikasi');
  }

  @override
  Future<int> markAllAsRead() async => 0;

  @override
  Future<int> unreadCount() async => 1;
}

void main() {
  test('restores notification state when marking it as read fails', () async {
    final repository = _FailingNotificationRepository();
    final bloc = NotificationsBloc(
      getNotificationsUseCase: GetNotificationsUseCase(repository),
      markNotificationReadUseCase: MarkNotificationReadUseCase(repository),
      markAllNotificationsReadUseCase: MarkAllNotificationsReadUseCase(
        repository,
      ),
    );
    addTearDown(bloc.close);

    await bloc.load();
    await bloc.markAsRead('n1');

    expect(bloc.state.items.single.isRead, isFalse);
    expect(bloc.state.unreadCount, 1);
    expect(bloc.state.markingIds, isEmpty);
    expect(bloc.state.feedbackSuccess, isFalse);
    expect(
      bloc.state.feedbackMessage,
      contains('Gagal memperbarui notifikasi'),
    );
  });

  test('does not throw Bad state when closed while load is in flight', () async {
    final completer = Completer<NotificationPageResult>();
    final repository = _DelayedNotificationRepository(completer);
    final bloc = NotificationsBloc(
      getNotificationsUseCase: GetNotificationsUseCase(repository),
      markNotificationReadUseCase: MarkNotificationReadUseCase(repository),
      markAllNotificationsReadUseCase: MarkAllNotificationsReadUseCase(
        repository,
      ),
    );

    final loadFuture = bloc.load();
    await bloc.close();
    await expectLater(loadFuture, completes);
    await expectLater(bloc.load(), completes);

    completer.complete(const NotificationPageResult(items: [], unreadCount: 0));
  });
}

class _DelayedNotificationRepository implements NotificationRepositoryContract {
  final Completer<NotificationPageResult> completer;

  _DelayedNotificationRepository(this.completer);

  @override
  Future<NotificationPageResult> fetchNotifications({
    bool unreadOnly = false,
  }) => completer.future;

  @override
  Future<int?> markAsRead(String id) async => 0;

  @override
  Future<int> markAllAsRead() async => 0;

  @override
  Future<int> unreadCount() async => 0;
}
