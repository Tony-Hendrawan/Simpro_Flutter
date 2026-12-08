import '../repositories/users_repository_contract.dart';

class GetRolesUseCase {
  final UsersRepositoryContract _repository;

  const GetRolesUseCase(this._repository);

  Future<Map<String, dynamic>> call() => _repository.fetchRoles();
}
