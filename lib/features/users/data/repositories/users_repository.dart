import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../models/user_account_model.dart';

class UsersFetchResult {
  final List<UserAccountModel> users;
  final Map<String, String> roleLabels;
  final List<String> availableRoles;

  const UsersFetchResult({
    required this.users,
    this.roleLabels = const {},
    this.availableRoles = const [],
  });
}

class UserPermissionConfigData {
  final UserAccountModel user;
  final Map<String, List<String>> groups;
  final Set<String> effectivePermissions;
  final List<DashboardWidgetToggle> dashboardWidgets;

  const UserPermissionConfigData({
    required this.user,
    required this.groups,
    required this.effectivePermissions,
    required this.dashboardWidgets,
  });
}

class DashboardWidgetToggle {
  final String key;
  final String label;
  final String description;
  final bool visible;

  const DashboardWidgetToggle({
    required this.key,
    required this.label,
    required this.description,
    required this.visible,
  });
}

class UsersRepository {
  static const _cacheKey = 'users.list';

  Future<UsersFetchResult> fetchUsers({String search = '', String role = ''}) async {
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
            final hay =
                '${u.name} ${u.username} ${u.role} ${u.roleLabel}'.toLowerCase();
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

  Future<String> createUser(Map<String, dynamic> payload) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final res = await AppServices.instance.apiClient.post('/users', body: payload);
    return res.message;
  }

  Future<String> updateUser(int id, Map<String, dynamic> payload) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final res = await AppServices.instance.apiClient.put('/users/$id', body: payload);
    return res.message;
  }

  Future<UserPermissionConfigData> fetchUserPermissions(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final res = await AppServices.instance.apiClient.get('/users/$id/permissions');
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

  Future<String> saveUserPermissions({
    required int id,
    required List<String> permissions,
    required List<String> visibleDashboardWidgets,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final res = await AppServices.instance.apiClient.put(
      '/users/$id/permissions',
      body: {
        'permissions': permissions,
        'dashboard_widgets': visibleDashboardWidgets,
      },
    );
    return res.message;
  }

  Future<Map<String, dynamic>> fetchRoles() async {
    if (!AppServices.isInitialized) return const {};
    final res = await AppServices.instance.apiClient.get('/roles');
    return res.dataMap;
  }

  Future<String> saveRole({
    int? id,
    required String name,
    required List<String> permissions,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final res = id == null
        ? await AppServices.instance.apiClient.post(
            '/roles',
            body: {'name': name, 'permissions': permissions},
          )
        : await AppServices.instance.apiClient.put(
            '/roles/$id',
            body: {'name': name, 'permissions': permissions},
          );
    return res.message;
  }
}
