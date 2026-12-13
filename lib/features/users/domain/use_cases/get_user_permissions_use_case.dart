import '../entities/user_permission_config.dart';
import '../repositories/users_repository_contract.dart';

class GetUserPermissionsUseCase {
  final UsersRepositoryContract _repository;

  const GetUserPermissionsUseCase(this._repository);

  Future<UserPermissionConfigData> call(int id) {
    return _repository.fetchUserPermissions(id);
  }
}
