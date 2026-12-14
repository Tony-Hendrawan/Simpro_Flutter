import '../entities/authentication.dart';
import '../repositories/authentication_repository.dart';

class GetCurrentUserUseCase {
  final AuthenticationRepository _repository;

  const GetCurrentUserUseCase(this._repository);

  Future<Authentication?> call() => _repository.getCurrentUser();
}
