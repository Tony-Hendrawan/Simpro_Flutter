import '../models/authentication_model.dart';

abstract interface class AuthenticationRemoteDataSource {
  Future<AuthenticationModel> loginWithUsernamePassword({
    required String username,
    required String password,
    String deviceName,
  });

  Future<AuthenticationModel> fetchMe({required String currentToken});

  Future<void> logout();

  Future<AuthenticationModel> updateUsername({
    required String username,
    String? name,
    required String currentToken,
  });

  Future<AuthenticationModel> updateProfile({
    required String name,
    String? email,
    required String currentToken,
  });

  Future<String> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  });
}
