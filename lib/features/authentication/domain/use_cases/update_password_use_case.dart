import 'package:fpdart/fpdart.dart';

import '../repositories/authentication_repository.dart';

class UpdatePasswordUseCase {
  final AuthenticationRepository _repository;

  const UpdatePasswordUseCase(this._repository);

  Future<Either<String, String>> call({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) {
    return _repository.updatePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
      newPasswordConfirmation: newPasswordConfirmation,
    );
  }
}
