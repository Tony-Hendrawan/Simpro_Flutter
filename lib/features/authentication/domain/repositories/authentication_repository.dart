import 'package:fpdart/fpdart.dart';
import '../entities/auth_error.dart';
import '../entities/authentication.dart';

abstract interface class AuthenticationRepository {
  Future<Either<AuthError, Authentication>> loginWithUsernamePassword({
    required String username,
    required String password,
  });

  Future<Either<String, Authentication>> refreshProfile();

  Future<Either<String, Authentication>> updateUsername(
    String username, {
    String? name,
  });

  Future<Either<String, Authentication>> updateProfile({
    required String name,
    String? email,
  });

  Future<Either<String, String>> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  });

  Future<void> logout();

  Future<Authentication?> getCurrentUser();
}
