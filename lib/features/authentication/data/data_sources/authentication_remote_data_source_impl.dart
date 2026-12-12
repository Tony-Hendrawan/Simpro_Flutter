import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../models/authentication_model.dart';
import 'authentication_remote_data_source.dart';

class AuthenticationRemoteDataSourceImpl
    implements AuthenticationRemoteDataSource {
  final ApiClient apiClient;

  const AuthenticationRemoteDataSourceImpl({required this.apiClient});

  @override
  Future<AuthenticationModel> loginWithUsernamePassword({
    required String username,
    required String password,
    String deviceName = 'Aplikasi Mobile',
  }) async {
    final res = await apiClient.post(
      '/auth/login',
      auth: false,
      body: {
        'username': username.trim(),
        'password': password,
        'device_name': deviceName,
      },
    );
    final model = AuthenticationModel.fromJson(res.raw);
    if (model.token.isEmpty) {
      throw const ApiException(
        'Respons login tidak valid (token autentikasi kosong).',
        statusCode: 502,
      );
    }
    return model;
  }

  @override
  Future<AuthenticationModel> fetchMe({required String currentToken}) async {
    final res = await apiClient.get('/auth/me');
    return AuthenticationModel.fromJson(
      res.raw,
      overrideToken: currentToken,
    );
  }

  @override
  Future<void> logout() async {
    await apiClient.post('/auth/logout');
  }

  @override
  Future<AuthenticationModel> updateUsername({
    required String username,
    String? name,
    required String currentToken,
  }) async {
    final res = await apiClient.put(
      '/auth/profile',
      body: {
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        'username': username.trim(),
      },
    );
    return AuthenticationModel.fromJson(
      res.raw,
      overrideToken: currentToken,
    );
  }

  @override
  Future<AuthenticationModel> updateProfile({
    required String name,
    String? email,
    required String currentToken,
  }) async {
    final res = await apiClient.put(
      '/auth/profile',
      body: {
        'name': name.trim(),
        'email': email?.trim() ?? '',
      },
    );
    return AuthenticationModel.fromJson(
      res.raw,
      overrideToken: currentToken,
    );
  }

  @override
  Future<String> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async {
    final res = await apiClient.post(
      '/auth/update-password',
      body: {
        'current_password': currentPassword,
        'new_password': newPassword,
        'new_password_confirmation': newPasswordConfirmation,
      },
    );
    return res.message;
  }
}
