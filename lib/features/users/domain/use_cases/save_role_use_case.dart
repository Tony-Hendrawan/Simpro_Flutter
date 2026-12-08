import '../repositories/users_repository_contract.dart';

class SaveRoleUseCase {
  final UsersRepositoryContract _repository;

  const SaveRoleUseCase(this._repository);

  Future<String> call({
    int? id,
    required String name,
    required List<String> permissions,
  }) {
    return _repository.saveRole(id: id, name: name, permissions: permissions);
  }
}
