import '../../domain/entities/authentication.dart';

class AuthenticationModel extends Authentication {
  const AuthenticationModel({
    required super.id,
    required super.name,
    required super.username,
    super.email,
    required super.role,
    super.roleLabel,
    super.isOwner,
    super.canManagePermissions,
    super.roles,
    super.permissions,
    required super.token,
  });

  factory AuthenticationModel.fromJson(
    Map<String, dynamic> json, {
    String? overrideToken,
  }) {
    final container = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;
    final user = container['user'] is Map
        ? Map<String, dynamic>.from(container['user'] as Map)
        : container;

    final rawRoles = user['roles'];
    final rawPermissions = user['permissions'];

    final roles = rawRoles is List
        ? rawRoles.map((e) => '$e').where((e) => e.isNotEmpty).toList()
        : const <String>[];
    final permissions = rawPermissions is List
        ? rawPermissions.map((e) => '$e').where((e) => e.isNotEmpty).toList()
        : const <String>[];

    final role = (user['role']?.toString() ?? '').trim();
    final isOwner =
        (user['is_owner'] == true) ||
        (role.toLowerCase() == 'owner' || roles.contains('owner'));

    final parsedToken =
        (overrideToken ??
                container['token']?.toString() ??
                json['token']?.toString() ??
                user['token']?.toString() ??
                '')
            .trim();

    return AuthenticationModel(
      id: (user['id'] as num?)?.toInt() ?? 0,
      name: user['name']?.toString() ?? '',
      username: user['username']?.toString() ?? '',
      email: user['email']?.toString() ?? '',
      role: role,
      roleLabel: user['role_label']?.toString() ?? '',
      isOwner: isOwner,
      canManagePermissions: user['can_manage_permissions'] == true,
      roles: roles,
      permissions: permissions,
      token: parsedToken,
    );
  }

  /// Simpan hanya metadata user non-rahasia (token disimpan di SecureTokenStore).
  Map<String, dynamic> toJson({bool includeToken = false}) {
    return {
      'id': id,
      'name': name,
      'username': username,
      'email': email,
      'role': role,
      'role_label': roleLabel,
      'is_owner': isOwner,
      'can_manage_permissions': canManagePermissions,
      'roles': roles,
      'permissions': permissions,
      if (includeToken) 'token': token,
    };
  }
}
