import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../models/user_account_model.dart';
import '../../domain/entities/user_permission_config.dart';
import '../../domain/entities/users_fetch_result.dart';
import '../../domain/repositories/users_repository_contract.dart';

class UsersRepository implements UsersRepositoryContract {
  static const _cacheKey = 'users.list';

  @override
  Future<UsersFetchResult> fetchUsers({
    String search = '',
    String role = '',
  }) async {
    if (!AppServices.isInitialized) return const UsersFetchResult(users: []);
    final services = AppServices.instance;
    final trimmedSearch = search.trim();
    final trimmedRole = role.trim();
    final filtered = trimmedSearch.isNotEmpty || trimmedRole.isNotEmpty;
    try {
      final res = await services.apiClient.get(
        '/users',
        query: {
          if (trimmedSearch.isNotEmpty) 'search': trimmedSearch,
          if (trimmedRole.isNotEmpty) 'role': trimmedRole,
          'per_page': 50,
        },
      );
      if (!filtered) {
        await services.db.writeCache(_cacheKey, res.raw);
      }
      return _parseUsersRaw(res.raw);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheMap(_cacheKey);
        if (cached != null) {
          return _parseUsersRaw(
            cached,
            searchFilter: trimmedSearch,
            roleFilter: trimmedRole,
          );
        }
      }
      rethrow;
    }
  }

  UsersFetchResult _parseUsersRaw(
    Map<String, dynamic> raw, {
    String searchFilter = '',
    String roleFilter = '',
  }) {
    final meta = raw['meta'] is Map
        ? Map<String, dynamic>.from(raw['meta'] as Map)
        : const <String, dynamic>{};
    final needle = searchFilter.toLowerCase();
    final users = (raw['data'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => UserAccountModel.fromJson(Map<String, dynamic>.from(e)))
        .where((u) {
          if (roleFilter.isNotEmpty && u.role != roleFilter) return false;
          if (needle.isNotEmpty) {
            final hay = '${u.name} ${u.username} ${u.role} ${u.roleLabel}'
                .toLowerCase();
            if (!hay.contains(needle)) return false;
          }
          return true;
        })
        .toList();
    final roleLabelsRaw = meta['role_labels'] is Map
        ? Map<String, dynamic>.from(meta['role_labels'] as Map)
        : const <String, dynamic>{};
    final roleLabels = roleLabelsRaw.map((k, v) => MapEntry(k, '$v'));
    final availRoles = (meta['available_roles'] as List? ?? const [])
        .map((e) => '$e')
        .toList();
    return UsersFetchResult(
      users: users,
      roleLabels: roleLabels,
      availableRoles: availRoles,
    );
  }

  @override
  Future<String> createUser(Map<String, dynamic> payload) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'user.create',
      entityType: 'user',
      operation: 'create',
      label: 'Tambah pengguna',
      method: 'POST',
      path: '/users',
      payload: payload,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<String> updateUser(int id, Map<String, dynamic> payload) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'user.update',
      entityType: 'user',
      operation: 'update',
      serverEntityId: '$id',
      label: 'Perbarui pengguna',
      method: 'PUT',
      path: '/users/$id',
      payload: payload,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<UserPermissionConfigData> fetchUserPermissions(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final res = await AppServices.instance.apiClient.get(
      '/users/$id/permissions',
    );
    final data = res.dataMap;
    final user = UserAccountModel.fromJson(
      data['user'] is Map
          ? Map<String, dynamic>.from(data['user'] as Map)
          : const <String, dynamic>{},
    );
    final rawGroups = data['groups'] is Map
        ? Map<String, dynamic>.from(data['groups'] as Map)
        : const <String, dynamic>{};
    final groups = <String, List<String>>{};
    rawGroups.forEach((group, list) {
      if (list is List) {
        groups[group] = list
            .whereType<Map>()
            .map((p) => p['name'] as String? ?? '')
            .where((n) => n.isNotEmpty)
            .toList();
      }
    });
    final effective = (data['effective_permissions'] as List? ?? const [])
        .map((e) => '$e')
        .toSet();
    final widgets = (data['dashboard_widgets'] as List? ?? const [])
        .whereType<Map>()
        .map((w) {
          final m = Map<String, dynamic>.from(w);
          return DashboardWidgetToggle(
            key: m['key'] as String? ?? '',
            label: m['label'] as String? ?? '',
            description: m['description'] as String? ?? '',
            visible: m['visible'] as bool? ?? true,
          );
        })
        .where((w) => w.key.isNotEmpty)
        .toList();

    return UserPermissionConfigData(
      user: user,
      groups: groups,
      effectivePermissions: effective,
      dashboardWidgets: widgets,
    );
  }

  @override
  Future<String> saveUserPermissions({
    required int id,
    required List<String> permissions,
    required List<String> visibleDashboardWidgets,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final payload = {
      'permissions': permissions,
      'dashboard_widgets': visibleDashboardWidgets,
    };
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'user.permissions.update',
      entityType: 'user_permission',
      operation: 'update',
      serverEntityId: '$id',
      label: 'Perbarui izin pengguna',
      method: 'PUT',
      path: '/users/$id/permissions',
      payload: payload,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<Map<String, dynamic>> fetchRoles() async {
    if (!AppServices.isInitialized) return const {};
    final res = await AppServices.instance.apiClient.get('/roles');
    return res.dataMap;
  }

  @override
  Future<String> saveRole({
    int? id,
    required String name,
    required List<String> permissions,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final payload = {'name': name, 'permissions': permissions};
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: id == null ? 'role.create' : 'role.update',
      entityType: 'role',
      operation: id == null ? 'create' : 'update',
      serverEntityId: id?.toString(),
      label: id == null ? 'Tambah peran' : 'Perbarui peran',
      method: id == null ? 'POST' : 'PUT',
      path: id == null ? '/roles' : '/roles/$id',
      payload: payload,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }
}
