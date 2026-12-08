import '../repositories/users_repository_contract.dart';

class SaveUserUseCase {
  final UsersRepositoryContract _repository;

  const SaveUserUseCase(this._repository);

  Future<String> create(Map<String, dynamic> payload) =>
      _repository.createUser(payload);

  Future<String> update(int id, Map<String, dynamic> payload) =>
      _repository.updateUser(id, payload);
}
