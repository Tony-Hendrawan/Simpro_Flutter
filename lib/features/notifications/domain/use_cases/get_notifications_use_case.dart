import '../entities/notification_page_result.dart';
import '../repositories/notification_repository_contract.dart';

class GetNotificationsUseCase {
  final NotificationRepositoryContract _repository;

  const GetNotificationsUseCase(this._repository);

  Future<NotificationPageResult> call({bool unreadOnly = false}) {
    return _repository.fetchNotifications(unreadOnly: unreadOnly);
  }
}
