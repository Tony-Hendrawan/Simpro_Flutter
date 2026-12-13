import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/use_cases/get_notifications_use_case.dart';
import '../../domain/use_cases/mark_all_notifications_read_use_case.dart';
import '../../domain/use_cases/mark_notification_read_use_case.dart';
import 'notifications_event.dart';
import 'notifications_state.dart';

class NotificationsBloc extends Bloc<NotificationsEvent, NotificationsState> {
  final GetNotificationsUseCase getNotificationsUseCase;
  final MarkNotificationReadUseCase markNotificationReadUseCase;
  final MarkAllNotificationsReadUseCase markAllNotificationsReadUseCase;
  final Set<String> _pendingNotificationIds = {};
  int _loadSequence = 0;
  int _actionSequence = 0;
  bool _markAllPending = false;

  NotificationsBloc({
    required this.getNotificationsUseCase,
    required this.markNotificationReadUseCase,
    required this.markAllNotificationsReadUseCase,
  }) : super(const NotificationsState()) {
    on<NotificationsLoadRequested>(_onLoadRequested);
    on<NotificationReadRequested>(_onReadRequested);
    on<NotificationsMarkAllReadRequested>(_onMarkAllReadRequested);
  }

  Future<void> load({bool? unreadOnly, bool silent = false}) async {
    if (isClosed) return;
    final requestId = ++_loadSequence;
    final completion = stream.firstWhere(
      (next) => next.completedLoadId == requestId,
      orElse: () => state,
    );
    add(
      NotificationsLoadRequested(
        requestId: requestId,
        unreadOnly: unreadOnly ?? state.unreadOnly,
        silent: silent,
      ),
    );
    await completion;
  }

  Future<void> markAsRead(
    String notificationId, {
    bool showFeedback = false,
  }) async {
    if (isClosed ||
        _markAllPending ||
        state.markingAll ||
        _pendingNotificationIds.contains(notificationId) ||
        state.markingIds.contains(notificationId) ||
        !state.items.any((item) => item.id == notificationId && !item.isRead)) {
      return;
    }

    final requestId = ++_actionSequence;
    final completion = stream.firstWhere(
      (next) => next.completedActionId == requestId,
      orElse: () => state,
    );
    _pendingNotificationIds.add(notificationId);
    add(
      NotificationReadRequested(
        requestId: requestId,
        notificationId: notificationId,
        showFeedback: showFeedback,
      ),
    );
    try {
      await completion;
    } finally {
      _pendingNotificationIds.remove(notificationId);
    }
  }

  Future<void> markAllAsRead() async {
    final hasAnyUnread =
        state.unreadCount > 0 || state.items.any((item) => !item.isRead);
    if (isClosed ||
        _markAllPending ||
        _pendingNotificationIds.isNotEmpty ||
        state.markingAll ||
        !hasAnyUnread) {
      return;
    }

    final requestId = ++_actionSequence;
    final completion = stream.firstWhere(
      (next) => next.completedActionId == requestId,
      orElse: () => state,
    );
    _markAllPending = true;
    add(NotificationsMarkAllReadRequested(requestId: requestId));
    try {
      await completion;
    } finally {
      _markAllPending = false;
    }
  }

  Future<void> _onLoadRequested(
    NotificationsLoadRequested event,
    Emitter<NotificationsState> emit,
  ) async {
    if (event.requestId == _loadSequence && !event.silent) {
      emit(
        state.copyWith(
          loading: true,
          unreadOnly: event.unreadOnly,
          clearError: true,
          feedbackMessage: null,
        ),
      );
    } else if (event.requestId == _loadSequence) {
      emit(
        state.copyWith(
          unreadOnly: event.unreadOnly,
          clearError: true,
          feedbackMessage: null,
        ),
      );
    }

    try {
      final result = await getNotificationsUseCase(
        unreadOnly: event.unreadOnly,
      );
      if (event.requestId == _loadSequence) {
        emit(
          state.copyWith(
            items: result.items,
            unreadCount: result.unreadCount,
            fromCache: result.fromCache,
            loading: false,
            clearError: true,
            completedLoadId: event.requestId,
          ),
        );
      } else {
        emit(state.copyWith(completedLoadId: event.requestId));
      }
    } catch (error) {
      if (event.requestId == _loadSequence) {
        emit(
          state.copyWith(
            loading: false,
            error: error.toString(),
            completedLoadId: event.requestId,
          ),
        );
      } else {
        emit(state.copyWith(completedLoadId: event.requestId));
      }
    }
  }

  Future<void> _onReadRequested(
    NotificationReadRequested event,
    Emitter<NotificationsState> emit,
  ) async {
    final previousItems = state.items;
    final previousUnread = state.unreadCount;
    final nextUnread = (previousUnread - 1).clamp(0, 9999).toInt();
    final markingIds = [...state.markingIds, event.notificationId];

    emit(
      state.copyWith(
        markingIds: markingIds,
        items: state.items
            .map(
              (item) => item.id == event.notificationId
                  ? item.copyWith(isRead: true)
                  : item,
            )
            .toList(),
        unreadCount: nextUnread,
        feedbackMessage: null,
      ),
    );

    try {
      final serverUnread = await markNotificationReadUseCase(
        event.notificationId,
      );
      final effectiveUnread = serverUnread ?? nextUnread;
      final updatedItems = state.unreadOnly
          ? state.items
                .where((item) => item.id != event.notificationId)
                .toList()
          : state.items;
      emit(
        state.copyWith(
          items: updatedItems,
          unreadCount: effectiveUnread,
          markingIds: state.markingIds
              .where((id) => id != event.notificationId)
              .toList(),
          feedbackMessage: event.showFeedback
              ? 'Notifikasi ditandai sudah dibaca.'
              : null,
          feedbackSuccess: true,
          feedbackId: event.requestId,
          completedActionId: event.requestId,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          items: previousItems,
          unreadCount: previousUnread,
          markingIds: state.markingIds
              .where((id) => id != event.notificationId)
              .toList(),
          feedbackMessage: error.toString(),
          feedbackSuccess: false,
          feedbackId: event.requestId,
          completedActionId: event.requestId,
        ),
      );
    }
  }

  Future<void> _onMarkAllReadRequested(
    NotificationsMarkAllReadRequested event,
    Emitter<NotificationsState> emit,
  ) async {
    final previousItems = state.items;
    final previousUnread = state.unreadCount;
    emit(
      state.copyWith(
        markingAll: true,
        items: state.unreadOnly
            ? const []
            : state.items.map((item) => item.copyWith(isRead: true)).toList(),
        unreadCount: 0,
        feedbackMessage: null,
      ),
    );

    try {
      final serverUnread = await markAllNotificationsReadUseCase();
      emit(
        state.copyWith(
          markingAll: false,
          unreadCount: serverUnread,
          feedbackMessage: 'Semua notifikasi telah ditandai dibaca.',
          feedbackSuccess: true,
          feedbackId: event.requestId,
          completedActionId: event.requestId,
        ),
      );
      if (!isClosed) {
        final refreshId = ++_loadSequence;
        add(
          NotificationsLoadRequested(
            requestId: refreshId,
            unreadOnly: state.unreadOnly,
            silent: true,
          ),
        );
      }
    } catch (error) {
      emit(
        state.copyWith(
          markingAll: false,
          items: previousItems,
          unreadCount: previousUnread,
          feedbackMessage: error.toString(),
          feedbackSuccess: false,
          feedbackId: event.requestId,
          completedActionId: event.requestId,
        ),
      );
    }
  }
}
