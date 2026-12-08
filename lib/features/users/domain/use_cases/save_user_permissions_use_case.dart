import '../repositories/users_repository_contract.dart';

class SaveUserPermissionsUseCase {
  final UsersRepositoryContract _repository;

  const SaveUserPermissionsUseCase(this._repository);

  Future<String> call({
    required int id,
    required List<String> permissions,
    required List<String> visibleDashboardWidgets,
  }) {
    return _repository.saveUserPermissions(
      id: id,
      permissions: permissions,
      visibleDashboardWidgets: visibleDashboardWidgets,
    );
  }
}
