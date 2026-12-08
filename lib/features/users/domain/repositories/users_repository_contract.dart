import '../entities/user_permission_config.dart';
import '../entities/users_fetch_result.dart';

abstract interface class UsersRepositoryContract {
  Future<UsersFetchResult> fetchUsers({String search = '', String role = ''});
  Future<Map<String, dynamic>> fetchRoles();
  Future<UserPermissionConfigData> fetchUserPermissions(int id);
  Future<String> createUser(Map<String, dynamic> payload);
  Future<String> updateUser(int id, Map<String, dynamic> payload);
  Future<String> saveUserPermissions({
    required int id,
    required List<String> permissions,
    required List<String> visibleDashboardWidgets,
  });
  Future<String> saveRole({
    int? id,
    required String name,
    required List<String> permissions,
  });
}
