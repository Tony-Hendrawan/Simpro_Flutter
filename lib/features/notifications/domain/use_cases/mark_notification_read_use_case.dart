import '../repositories/notification_repository_contract.dart';

class MarkNotificationReadUseCase {
  final NotificationRepositoryContract _repository;

  const MarkNotificationReadUseCase(this._repository);

  Future<int?> call(String id) {
    return _repository.markAsRead(id);
  }
}
