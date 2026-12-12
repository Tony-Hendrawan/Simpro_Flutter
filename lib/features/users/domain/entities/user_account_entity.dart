class UserAccountEntity {
  final int id;
  final String name;
  final String username;
  final String
  role; // 'owner','admin','logistik','keuangan','pengawas','konsultan','survei','administrasi','marketing'
  final String joinDate;
  final String roleLabel;
  final bool isOwner;
  final bool canManagePermissions;

  const UserAccountEntity({
    required this.id,
    required this.name,
    required this.username,
    required this.role,
    required this.joinDate,
    this.roleLabel = '',
    this.isOwner = false,
    this.canManagePermissions = false,
  });
}
