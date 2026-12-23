part of 'users_bloc.dart';

class UsersState {
  final UsersFetchResult usersResult;
  final List<Map<String, dynamic>> roles;
  final List<String> allPermissions;
  final bool loading;
  final String? error;
  final String? rolesError;

  const UsersState({
    this.usersResult = const UsersFetchResult(users: []),
    this.roles = const [],
    this.allPermissions = const [],
    this.loading = true,
    this.error,
    this.rolesError,
  });
}
