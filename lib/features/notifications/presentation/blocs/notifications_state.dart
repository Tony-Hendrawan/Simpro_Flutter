import 'package:equatable/equatable.dart';

import '../../domain/entities/notification_entity.dart';

class NotificationsState extends Equatable {
  final List<AppNotificationEntity> items;
  final int unreadCount;
  final bool unreadOnly;
  final bool loading;
  final bool markingAll;
  final List<String> markingIds;
  final bool fromCache;
  final String? error;
  final String? feedbackMessage;
  final bool feedbackSuccess;
  final int feedbackId;
  final int completedLoadId;
  final int completedActionId;

  const NotificationsState({
    this.items = const [],
    this.unreadCount = 0,
    this.unreadOnly = false,
    this.loading = true,
    this.markingAll = false,
    this.markingIds = const [],
    this.fromCache = false,
    this.error,
    this.feedbackMessage,
    this.feedbackSuccess = false,
    this.feedbackId = 0,
    this.completedLoadId = 0,
    this.completedActionId = 0,
  });

  NotificationsState copyWith({
    List<AppNotificationEntity>? items,
    int? unreadCount,
    bool? unreadOnly,
    bool? loading,
    bool? markingAll,
    List<String>? markingIds,
    bool? fromCache,
    String? error,
    bool clearError = false,
    String? feedbackMessage,
    bool? feedbackSuccess,
    int? feedbackId,
    int? completedLoadId,
    int? completedActionId,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      unreadCount: unreadCount ?? this.unreadCount,
      unreadOnly: unreadOnly ?? this.unreadOnly,
      loading: loading ?? this.loading,
      markingAll: markingAll ?? this.markingAll,
      markingIds: markingIds ?? this.markingIds,
      fromCache: fromCache ?? this.fromCache,
      error: clearError ? null : error ?? this.error,
      feedbackMessage: feedbackMessage,
      feedbackSuccess: feedbackSuccess ?? this.feedbackSuccess,
      feedbackId: feedbackId ?? this.feedbackId,
      completedLoadId: completedLoadId ?? this.completedLoadId,
      completedActionId: completedActionId ?? this.completedActionId,
    );
  }

  @override
  List<Object?> get props => [
    items,
    unreadCount,
    unreadOnly,
    loading,
    markingAll,
    markingIds,
    fromCache,
    error,
    feedbackMessage,
    feedbackSuccess,
    feedbackId,
    completedLoadId,
    completedActionId,
  ];
}
