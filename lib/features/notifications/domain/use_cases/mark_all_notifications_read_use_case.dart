import '../repositories/notification_repository_contract.dart';

class MarkAllNotificationsReadUseCase {
  final NotificationRepositoryContract _repository;

  const MarkAllNotificationsReadUseCase(this._repository);

  Future<int> call() {
    return _repository.markAllAsRead();
  }
}
