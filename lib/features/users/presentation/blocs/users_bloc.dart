import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/users_fetch_result.dart';
import '../../domain/use_cases/get_roles_use_case.dart';
import '../../domain/use_cases/get_users_use_case.dart';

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

class UsersBloc extends Cubit<UsersState> {
  final GetUsersUseCase getUsersUseCase;
  final GetRolesUseCase getRolesUseCase;
  int _loadSequence = 0;

  UsersBloc({required this.getUsersUseCase, required this.getRolesUseCase})
    : super(const UsersState());

  Future<UsersState> load({
    required bool isOwner,
    required String search,
  }) async {
    final sequence = ++_loadSequence;
    emit(
      UsersState(
        usersResult: state.usersResult,
        roles: state.roles,
        allPermissions: state.allPermissions,
        loading: true,
      ),
    );

    UsersFetchResult? userResult;
    Map<String, dynamic>? rolesData;
    String? userError;
    String? roleError;
    try {
      userResult = await getUsersUseCase(search: search);
    } catch (error) {
      userError = error.toString();
    }
    if (isOwner) {
      try {
        rolesData = await getRolesUseCase();
      } catch (error) {
        roleError = error.toString();
      }
    }
    if (sequence == _loadSequence) {
      final roles = (rolesData?['roles'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      final permissions = (rolesData?['all_permissions'] as List? ?? const [])
          .map((value) => '$value')
          .toList();
      emit(
        UsersState(
          usersResult: userResult ?? state.usersResult,
          roles: rolesData == null ? state.roles : roles,
          allPermissions: rolesData == null
              ? state.allPermissions
              : permissions,
          loading: false,
          error: userError,
          rolesError: roleError,
        ),
      );
    }
    return state;
  }
}
