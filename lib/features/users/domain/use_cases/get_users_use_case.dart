import '../entities/users_fetch_result.dart';
import '../repositories/users_repository_contract.dart';

class GetUsersUseCase {
  final UsersRepositoryContract _repository;

  const GetUsersUseCase(this._repository);

  Future<UsersFetchResult> call({String search = '', String role = ''}) {
    return _repository.fetchUsers(search: search, role: role);
  }
}
