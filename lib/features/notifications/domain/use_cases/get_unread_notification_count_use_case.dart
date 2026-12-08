import '../repositories/notification_repository_contract.dart';

class GetUnreadNotificationCountUseCase {
  final NotificationRepositoryContract _repository;

  const GetUnreadNotificationCountUseCase(this._repository);

  Future<int> call() {
    return _repository.unreadCount();
  }
}
