import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:simpro/features/authentication/domain/entities/auth_error.dart';
import 'package:simpro/features/authentication/domain/entities/authentication.dart';
import 'package:simpro/features/authentication/domain/repositories/authentication_repository.dart';
import 'package:simpro/features/authentication/domain/use_cases/get_current_user_use_case.dart';
import 'package:simpro/features/authentication/domain/use_cases/logout_use_case.dart';
import 'package:simpro/features/authentication/domain/use_cases/refresh_profile_use_case.dart';
import 'package:simpro/features/authentication/domain/use_cases/update_password_use_case.dart';
import 'package:simpro/features/authentication/domain/use_cases/update_profile_use_case.dart';
import 'package:simpro/features/profile/presentation/blocs/profile_bloc.dart';

class _FakeAuthRepo implements AuthenticationRepository {
  Authentication? currentUser;
  Either<String, Authentication>? refreshResult;
  Either<String, Authentication>? updateProfileResult;
  Either<String, String>? updatePasswordResult;
  bool loggedOut = false;

  @override
  Future<Authentication?> getCurrentUser() async => currentUser;

  @override
  Future<Either<String, Authentication>> refreshProfile() async =>
      refreshResult ?? Right(currentUser!);

  @override
  Future<Either<String, Authentication>> updateProfile({
    required String name,
    String? email,
  }) async =>
      updateProfileResult ??
      Right(
        Authentication(
          id: currentUser?.id ?? 1,
          name: name,
          username: currentUser?.username ?? 'owner',
          email: email ?? '',
          role: currentUser?.role ?? 'owner',
          token: currentUser?.token ?? 'tok',
        ),
      );

  @override
  Future<Either<String, String>> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async =>
      updatePasswordResult ?? const Right('Kata sandi berhasil diperbarui.');

  @override
  Future<void> logout() async {
    loggedOut = true;
    currentUser = null;
  }

  @override
  Future<Either<AuthError, Authentication>> loginWithUsernamePassword({
    required String username,
    required String password,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<Either<String, Authentication>> updateUsername(
    String username, {
    String? name,
  }) {
    throw UnimplementedError();
  }
}

void main() {
  const initialUser = Authentication(
    id: 1,
    name: 'Budi',
    username: 'budi',
    email: 'budi@simpro.id',
    role: 'owner',
    roleLabel: 'Owner',
    isOwner: true,
    token: 't1',
  );

  ProfileBloc buildBloc(_FakeAuthRepo repo) {
    return ProfileBloc(
      getCurrentUser: GetCurrentUserUseCase(repo),
      refreshProfile: RefreshProfileUseCase(repo),
      updateProfile: UpdateProfileUseCase(repo),
      updatePassword: UpdatePasswordUseCase(repo),
      logout: LogoutUseCase(repo),
    );
  }

  test('ProfileLoadRequested emits current user', () async {
    final repo = _FakeAuthRepo()..currentUser = initialUser;
    final bloc = buildBloc(repo);
    addTearDown(bloc.close);

    bloc.add(const ProfileLoadRequested());
    await expectLater(
      bloc.stream,
      emits(predicate((s) => (s as dynamic).user?.username == 'budi')),
    );
    expect(bloc.state.isOffline, isFalse);
  });

  test('refresh marks offline on failure and online on success', () async {
    final repo = _FakeAuthRepo()
      ..currentUser = initialUser
      ..refreshResult = const Left('Tidak ada koneksi');
    final bloc = buildBloc(repo);
    addTearDown(bloc.close);

    await bloc.refresh();
    expect(bloc.state.isOffline, isTrue);
    expect(bloc.state.error, 'Tidak ada koneksi');

    repo.refreshResult = const Right(initialUser);
    await bloc.refresh();
    expect(bloc.state.isOffline, isFalse);
    expect(bloc.state.user?.name, 'Budi');
  });

  test('saveProfile updates user and signOut clears user', () async {
    final repo = _FakeAuthRepo()..currentUser = initialUser;
    final bloc = buildBloc(repo);
    addTearDown(bloc.close);

    bloc.load();
    await bloc.saveProfile(name: 'Budi Santoso', email: 'baru@simpro.id');
    expect(bloc.state.user?.name, 'Budi Santoso');
    expect(bloc.state.user?.email, 'baru@simpro.id');

    await bloc.signOut();
    expect(repo.loggedOut, isTrue);
    expect(bloc.state.user, isNull);
  });
}
