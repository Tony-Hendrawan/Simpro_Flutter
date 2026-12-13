import 'user_account_entity.dart';

class UsersFetchResult {
  final List<UserAccountEntity> users;
  final Map<String, String> roleLabels;
  final List<String> availableRoles;

  const UsersFetchResult({
    required this.users,
    this.roleLabels = const {},
    this.availableRoles = const [],
  });
}
