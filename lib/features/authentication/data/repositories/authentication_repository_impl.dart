import 'package:flutter/foundation.dart';
import 'package:fpdart/fpdart.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/storage/session_store.dart';
import '../../domain/entities/auth_error.dart';
import '../../domain/entities/authentication.dart';
import '../../domain/repositories/authentication_repository.dart';
import '../data_sources/authentication_remote_data_source.dart';

class AuthenticationRepositoryImpl implements AuthenticationRepository {
  final AuthenticationRemoteDataSource remoteDataSource;
  final SessionStore sessionStore;
  final ValueChanged<Authentication?>? onUserChanged;
  final Future<void> Function()? onBeforeLogout;

  const AuthenticationRepositoryImpl({
    required this.remoteDataSource,
    required this.sessionStore,
    this.onUserChanged,
    this.onBeforeLogout,
  });

  @override
  Future<Either<AuthError, Authentication>> loginWithUsernamePassword({
    required String username,
    required String password,
  }) async {
    try {
      final authModel = await remoteDataSource.loginWithUsernamePassword(
        username: username,
        password: password,
      );
      await sessionStore.saveSession(authModel);
      onUserChanged?.call(authModel);
      return Right(authModel);
    } catch (e) {
      return Left(AuthError.fromException(e));
    }
  }

  @override
  Future<Either<String, Authentication>> refreshProfile() async {
    final cached = await sessionStore.readSession();
    if (cached == null || cached.token.isEmpty) {
      return const Left('Sesi belum tersedia.');
    }

    try {
      final fresh = await remoteDataSource.fetchMe(currentToken: cached.token);
      await sessionStore.updateUser(fresh);
      onUserChanged?.call(fresh);
      return Right(fresh);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        return Right(cached);
      }
      return Left(e.message);
    } catch (_) {
      return Right(cached);
    }
  }

  @override
  Future<Either<String, Authentication>> updateUsername(
    String username, {
    String? name,
  }) async {
    final cached = await sessionStore.readSession();
    if (cached == null || cached.token.isEmpty) {
      return const Left('Sesi tidak ditemukan. Silakan login kembali.');
    }
    try {
      final updated = await remoteDataSource.updateUsername(
        username: username,
        name: name,
        currentToken: cached.token,
      );
      await sessionStore.updateUser(updated);
      onUserChanged?.call(updated);
      return Right(updated);
    } on ApiException catch (e) {
      return Left(e.message);
    } catch (e) {
      return Left('Gagal memperbarui profil: $e');
    }
  }

  @override
  Future<Either<String, Authentication>> updateProfile({
    required String name,
    String? email,
  }) async {
    final cached = await sessionStore.readSession();
    if (cached == null || cached.token.isEmpty) {
      return const Left('Sesi tidak ditemukan. Silakan login kembali.');
    }
    try {
      final updated = await remoteDataSource.updateProfile(
        name: name,
        email: email,
        currentToken: cached.token,
      );
      await sessionStore.updateUser(updated);
      onUserChanged?.call(updated);
      return Right(updated);
    } on ApiException catch (e) {
      return Left(e.message);
    } catch (e) {
      return Left('Gagal memperbarui profil: $e');
    }
  }

  @override
  Future<Either<String, String>> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async {
    try {
      final message = await remoteDataSource.updatePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
        newPasswordConfirmation: newPasswordConfirmation,
      );
      return Right(message);
    } on ApiException catch (e) {
      return Left(e.message);
    } catch (e) {
      return Left('Gagal memperbarui kata sandi: $e');
    }
  }

  @override
  Future<void> logout() async {
    try {
      if (await sessionStore.hasToken()) {
        await remoteDataSource.logout();
      }
    } catch (_) {
      // Tetap lanjut bersihkan sesi lokal walau sedang offline.
    } finally {
      await onBeforeLogout?.call();
      await sessionStore.clearSession(clearEntityCache: true);
      onUserChanged?.call(null);
    }
  }

  @override
  Future<Authentication?> getCurrentUser() => sessionStore.readSession();
}
