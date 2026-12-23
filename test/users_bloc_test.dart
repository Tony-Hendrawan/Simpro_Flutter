import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/features/users/domain/entities/user_account_entity.dart';
import 'package:simpro/features/users/domain/entities/user_permission_config.dart';
import 'package:simpro/features/users/domain/entities/users_fetch_result.dart';
import 'package:simpro/features/users/domain/repositories/users_repository_contract.dart';
import 'package:simpro/features/users/domain/use_cases/get_roles_use_case.dart';
import 'package:simpro/features/users/domain/use_cases/get_users_use_case.dart';
import 'package:simpro/features/users/presentation/blocs/users_bloc.dart';

class _FakeUsersRepo implements UsersRepositoryContract {
  @override
  Future<UsersFetchResult> fetchUsers({
    String search = '',
    String role = '',
  }) async {
    return const UsersFetchResult(
      users: [
        UserAccountEntity(
          id: 1,
          name: 'Owner',
          username: 'owner',
          role: 'owner',
          joinDate: '2026-01-01',
          roleLabel: 'Owner',
          isOwner: true,
        ),
      ],
      roleLabels: {'owner': 'Owner'},
      availableRoles: ['owner'],
    );
  }

  @override
  Future<Map<String, dynamic>> fetchRoles() async {
    return {
      'roles': [
        {'id': 1, 'name': 'owner'},
      ],
      'all_permissions': ['users.view'],
    };
  }

  @override
  Future<UserPermissionConfigData> fetchUserPermissions(int id) {
    throw UnimplementedError();
  }

  @override
  Future<String> createUser(Map<String, dynamic> payload) {
    throw UnimplementedError();
  }

  @override
  Future<String> updateUser(int id, Map<String, dynamic> payload) {
    throw UnimplementedError();
  }

  @override
  Future<String> saveUserPermissions({
    required int id,
    required List<String> permissions,
    required List<String> visibleDashboardWidgets,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<String> saveRole({
    int? id,
    required String name,
    required List<String> permissions,
  }) {
    throw UnimplementedError();
  }
}

void main() {
  test('UsersBloc loads users and roles for owner', () async {
    final repo = _FakeUsersRepo();
    final bloc = UsersBloc(
      getUsersUseCase: GetUsersUseCase(repo),
      getRolesUseCase: GetRolesUseCase(repo),
    );
    addTearDown(bloc.close);

    final state = await bloc.load(isOwner: true, search: '');
    expect(state.loading, isFalse);
    expect(state.usersResult.users.length, 1);
    expect(state.usersResult.users.first.username, 'owner');
    expect(state.roles.length, 1);
    expect(state.allPermissions, ['users.view']);
  });
}
