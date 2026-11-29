import '../../../../core/ui/app_formatters.dart';
import '../../domain/entities/user_account_entity.dart';

class UserAccountModel extends UserAccountEntity {
  final String roleLabel;
  final bool isOwner;
  final bool canManagePermissions;

  const UserAccountModel({
    required super.id,
    required super.name,
    required super.username,
    required super.role,
    this.roleLabel = '',
    this.isOwner = false,
    this.canManagePermissions = false,
    required super.joinDate,
  });

  factory UserAccountModel.fromJson(Map<String, dynamic> json) {
    final role = json['role'] as String? ?? '';
    return UserAccountModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '-',
      username: json['username'] as String? ?? '-',
      role: role,
      roleLabel: json['role_label'] as String? ?? role.toUpperCase(),
      isOwner: json['is_owner'] as bool? ?? false,
      canManagePermissions: json['can_manage_permissions'] as bool? ?? false,
      joinDate: AppFormatters.dateShort(json['created_at'] as String?),
    );
  }
}
