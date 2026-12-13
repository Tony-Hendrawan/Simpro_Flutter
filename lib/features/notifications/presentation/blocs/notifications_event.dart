import 'package:equatable/equatable.dart';

abstract class NotificationsEvent extends Equatable {
  const NotificationsEvent();

  @override
  List<Object?> get props => [];
}

class NotificationsLoadRequested extends NotificationsEvent {
  final int requestId;
  final bool unreadOnly;
  final bool silent;

  const NotificationsLoadRequested({
    required this.requestId,
    required this.unreadOnly,
    this.silent = false,
  });

  @override
  List<Object?> get props => [requestId, unreadOnly, silent];
}

class NotificationReadRequested extends NotificationsEvent {
  final int requestId;
  final String notificationId;
  final bool showFeedback;

  const NotificationReadRequested({
    required this.requestId,
    required this.notificationId,
    required this.showFeedback,
  });

  @override
  List<Object?> get props => [requestId, notificationId, showFeedback];
}

class NotificationsMarkAllReadRequested extends NotificationsEvent {
  final int requestId;

  const NotificationsMarkAllReadRequested({required this.requestId});

  @override
  List<Object?> get props => [requestId];
}
