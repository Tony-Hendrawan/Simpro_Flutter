import 'package:fpdart/fpdart.dart';

import '../entities/authentication.dart';
import '../repositories/authentication_repository.dart';

class RefreshProfileUseCase {
  final AuthenticationRepository _repository;

  const RefreshProfileUseCase(this._repository);

  Future<Either<String, Authentication>> call() => _repository.refreshProfile();
}
