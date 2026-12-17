class Authentication {
  final int id;
  final String name;
  final String username;
  final String email;
  final String role;
  final String roleLabel;
  final bool isOwner;
  final bool canManagePermissions;
  final List<String> roles;
  final List<String> permissions;
  final String token;

  const Authentication({
    required this.id,
    required this.name,
    required this.username,
    this.email = '',
    required this.role,
    this.roleLabel = '',
    this.isOwner = false,
    this.canManagePermissions = false,
    this.roles = const [],
    this.permissions = const [],
    required this.token,
  });

  bool can(String permission) {
    if (isOwner || role.toLowerCase() == 'owner') return true;
    return permissions.contains(permission);
  }

  String get displayRole {
    final normalizedRole = role.trim().toLowerCase();
    final normalizedLabel = roleLabel.trim().toLowerCase();
    if (isOwner ||
        normalizedRole == 'owner' ||
        normalizedLabel == 'pemilik sistem') {
      return 'Pemilik Perusahaan';
    }
    return roleLabel.isNotEmpty ? roleLabel : role.toUpperCase();
  }
}
