import 'package:fpdart/fpdart.dart';

import '../entities/authentication.dart';
import '../repositories/authentication_repository.dart';

class UpdateProfileUseCase {
  final AuthenticationRepository _repository;

  const UpdateProfileUseCase(this._repository);

  Future<Either<String, Authentication>> call({
    required String name,
    String? email,
  }) {
    return _repository.updateProfile(name: name, email: email);
  }
}
