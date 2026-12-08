import 'user_account_entity.dart';

class UserPermissionConfigData {
  final UserAccountEntity user;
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
