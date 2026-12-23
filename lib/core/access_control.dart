import 'package:flutter/material.dart';

import 'di/app_services.dart';
import '../../features/authentication/domain/entities/authentication.dart';

/// Konstanta seluruh izin sistem sesuai Laravel `RoleAndPermissionSeeder`.
class AppPermissions {
  static const dashboardView = 'dashboard.view';
  static const dashboardActivities = 'dashboard.activities';

  static const clientsView = 'clients.view';
  static const clientsCreate = 'clients.create';
  static const clientsEdit = 'clients.edit';
  static const clientsDelete = 'clients.delete';

  static const projectsView = 'projects.view';
  static const projectsDetail = 'projects.detail';
  static const projectsCreate = 'projects.create';
  static const projectsEdit = 'projects.edit';
  static const projectsDelete = 'projects.delete';

  static const progressView = 'progress.view';
  static const progressCreate = 'progress.create';

  static const materialsView = 'materials.view';
  static const materialsCreate = 'materials.create';
  static const materialsEdit = 'materials.edit';
  static const materialsDelete = 'materials.delete';
  static const materialsDeleteRequested = 'materials.delete_requested';

  static const materialRequestsView = 'material_requests.view';
  static const materialRequestsCreate = 'material_requests.create';
  static const materialRequestsViewAll = 'material_requests.view_all';
  static const materialRequestsApprove = 'material_requests.approve';
  static const materialRequestsEdit = 'material_requests.edit';
  static const materialRequestsDelete = 'material_requests.delete';

  static const equipmentsView = 'equipments.view';
  static const equipmentsCreate = 'equipments.create';
  static const equipmentsEdit = 'equipments.edit';
  static const equipmentsDelete = 'equipments.delete';

  static const financeView = 'finance.view';
  static const financeCreate = 'finance.create';

  static const documentsView = 'documents.view';
  static const documentsCreate = 'documents.create';
  static const documentsDelete = 'documents.delete';
  static const documentsArchive = 'documents.archive';

  static const reportsView = 'reports.view';
  static const reportsExport = 'reports.export';
  static const reportsRecentExports = 'reports.recent_exports';

  static const usersView = 'users.view';
  static const usersCreate = 'users.create';
  static const usersEdit = 'users.edit';
  static const usersManagePermissions = 'users.manage_permissions';
  static const usersDelete = 'users.delete';

  static const siteSurveysView = 'site-surveys.view';
  static const siteSurveysCreate = 'site-surveys.create';
  static const siteSurveysEdit = 'site-surveys.edit';
  static const siteSurveysApprove = 'site-surveys.approve';
  static const siteSurveysDelete = 'site-surveys.delete';
  static const siteSurveysPhotoSetting = 'site-surveys.photo_setting';
  static const siteSurveysRequestsView = 'site-surveys.requests.view';
  static const siteSurveysRequestsViewAll = 'site-surveys.requests.view_all';
  static const siteSurveysRequestsCreate = 'site-surveys.requests.create';
  static const siteSurveysRequestsEdit = 'site-surveys.requests.edit';

  static const settingsView = 'settings.view';
  static const settingsEdit = 'settings.edit';
  static const settingsBackupDatabase = 'settings.backup_database';
}

class AccessControl {
  /// Cek izin aktif dari user API (`permissions[]` dinamis + bypass Owner).
  static bool canPermission(String permission) {
    if (!AppServices.isInitialized) return false;
    final user = AppServices.instance.currentUser;
    if (user == null) return false;
    return user.can(permission);
  }

  static Authentication? _resolveUser(Object? roleOrUser) {
    if (roleOrUser is Authentication) {
      return roleOrUser;
    }
    if (AppServices.isInitialized) {
      return AppServices.instance.currentUser;
    }
    return null;
  }

  /// Cek apakah akun memiliki peran Owner.
  static bool isUserOwner(Object? roleOrUser) {
    final user = _resolveUser(roleOrUser);
    if (user != null) {
      return user.isOwner ||
          user.role.toLowerCase() == 'owner' ||
          user.roles.any((r) => r.toLowerCase() == 'owner');
    }
    if (roleOrUser is String && roleOrUser.trim().isNotEmpty) {
      return roleOrUser.trim().toLowerCase() == 'owner';
    }
    return false;
  }

  /// Cek apakah akun memiliki peran Admin Sistem atau Admin IT.
  static bool isUserAdminSystem(Object? roleOrUser) {
    final user = _resolveUser(roleOrUser);
    if (user != null) {
      final role = user.role.toLowerCase();
      return role == 'admin' ||
          role == 'admin_it' ||
          user.roles.any(
            (r) => r.toLowerCase() == 'admin' || r.toLowerCase() == 'admin_it',
          );
    }
    if (roleOrUser is String && roleOrUser.trim().isNotEmpty) {
      final role = roleOrUser.trim().toLowerCase();
      return role == 'admin' || role == 'admin_it';
    }
    return false;
  }

  /// Evaluasi akses modul/rute penuh selaras Web (`ownerOnly`, `settingsAccess`, dan `permission`).
  static bool canAccessModule(
    Object? roleOrUser,
    String? permission, {
    bool ownerOnly = false,
    bool settingsAccess = false,
  }) {
    if (ownerOnly && !isUserOwner(roleOrUser)) {
      return false;
    }
    if (settingsAccess &&
        (permission == null || permission.trim().isEmpty) &&
        !isUserOwner(roleOrUser) &&
        !isUserAdminSystem(roleOrUser)) {
      return false;
    }
    if (permission == null || permission.trim().isEmpty) {
      return _resolveUser(roleOrUser) != null ||
          (roleOrUser is String && roleOrUser.trim().isNotEmpty);
    }
    return can(roleOrUser, permission);
  }

  /// Mendukung pengecekan dengan objek [Authentication] maupun `String? role` lama.
  /// Bila [roleOrUser] berupa String dan sesi API aktif ada, izin diambil dari `permissions[]` real user.
  static bool can(Object? roleOrUser, String permission) {
    if (roleOrUser is Authentication) {
      return roleOrUser.can(permission);
    }
    if (AppServices.isInitialized) {
      final liveUser = AppServices.instance.currentUser;
      if (liveUser != null) {
        return liveUser.can(permission);
      }
    }
    if (roleOrUser is String && roleOrUser.trim().isNotEmpty) {
      return rolePermissions[roleOrUser.toLowerCase()]?.contains(permission) ??
          false;
    }
    return false;
  }

  static bool get isOwner {
    if (!AppServices.isInitialized) return false;
    return isUserOwner(AppServices.instance.currentUser);
  }

  static Future<Authentication?> currentUser() async {
    if (!AppServices.isInitialized) return null;
    final cached = AppServices.instance.currentUser;
    if (cached != null) return cached;
    return AppServices.instance.authRepository.getCurrentUser();
  }

  /// Fallback peran statis hanya bila sesi belum ter-hydrate saat pengujian terisolasi.
  static const Map<String, Set<String>> rolePermissions = {
    'owner': {
      AppPermissions.dashboardView,
      AppPermissions.dashboardActivities,
      AppPermissions.clientsView,
      AppPermissions.clientsCreate,
      AppPermissions.clientsEdit,
      AppPermissions.clientsDelete,
      AppPermissions.projectsView,
      AppPermissions.projectsDetail,
      AppPermissions.projectsCreate,
      AppPermissions.projectsEdit,
      AppPermissions.projectsDelete,
      AppPermissions.progressView,
      AppPermissions.progressCreate,
      AppPermissions.materialsView,
      AppPermissions.materialsCreate,
      AppPermissions.materialsEdit,
      AppPermissions.materialsDelete,
      AppPermissions.materialsDeleteRequested,
      AppPermissions.materialRequestsView,
      AppPermissions.materialRequestsViewAll,
      AppPermissions.materialRequestsCreate,
      AppPermissions.materialRequestsEdit,
      AppPermissions.materialRequestsDelete,
      AppPermissions.materialRequestsApprove,
      AppPermissions.equipmentsView,
      AppPermissions.equipmentsCreate,
      AppPermissions.equipmentsEdit,
      AppPermissions.equipmentsDelete,
      AppPermissions.financeView,
      AppPermissions.financeCreate,
      AppPermissions.documentsView,
      AppPermissions.documentsCreate,
      AppPermissions.documentsDelete,
      AppPermissions.documentsArchive,
      AppPermissions.reportsView,
      AppPermissions.reportsExport,
      AppPermissions.reportsRecentExports,
      AppPermissions.usersView,
      AppPermissions.usersCreate,
      AppPermissions.usersEdit,
      AppPermissions.usersDelete,
      AppPermissions.usersManagePermissions,
      AppPermissions.siteSurveysView,
      AppPermissions.siteSurveysCreate,
      AppPermissions.siteSurveysEdit,
      AppPermissions.siteSurveysApprove,
      AppPermissions.siteSurveysDelete,
      AppPermissions.siteSurveysRequestsView,
      AppPermissions.siteSurveysRequestsViewAll,
      AppPermissions.siteSurveysRequestsCreate,
      AppPermissions.siteSurveysRequestsEdit,
      AppPermissions.settingsView,
      AppPermissions.settingsEdit,
      AppPermissions.settingsBackupDatabase,
    },
    'admin': {
      AppPermissions.dashboardView,
      AppPermissions.dashboardActivities,
      AppPermissions.clientsView,
      AppPermissions.clientsCreate,
      AppPermissions.clientsEdit,
      AppPermissions.clientsDelete,
      AppPermissions.projectsView,
      AppPermissions.projectsDetail,
      AppPermissions.projectsCreate,
      AppPermissions.projectsEdit,
      AppPermissions.projectsDelete,
      AppPermissions.progressView,
      AppPermissions.progressCreate,
      AppPermissions.materialsView,
      AppPermissions.materialsCreate,
      AppPermissions.materialsEdit,
      AppPermissions.materialsDelete,
      AppPermissions.materialRequestsView,
      AppPermissions.materialRequestsViewAll,
      AppPermissions.materialRequestsCreate,
      AppPermissions.materialRequestsEdit,
      AppPermissions.materialRequestsDelete,
      AppPermissions.materialRequestsApprove,
      AppPermissions.equipmentsView,
      AppPermissions.equipmentsCreate,
      AppPermissions.equipmentsEdit,
      AppPermissions.equipmentsDelete,
      AppPermissions.financeView,
      AppPermissions.financeCreate,
      AppPermissions.documentsView,
      AppPermissions.documentsCreate,
      AppPermissions.documentsDelete,
      AppPermissions.documentsArchive,
      AppPermissions.reportsView,
      AppPermissions.reportsExport,
      AppPermissions.reportsRecentExports,
      AppPermissions.usersView,
      AppPermissions.usersCreate,
      AppPermissions.usersEdit,
      AppPermissions.usersDelete,
      AppPermissions.usersManagePermissions,
      AppPermissions.siteSurveysView,
      AppPermissions.siteSurveysCreate,
      AppPermissions.siteSurveysEdit,
      AppPermissions.siteSurveysApprove,
      AppPermissions.siteSurveysRequestsView,
      AppPermissions.siteSurveysRequestsViewAll,
      AppPermissions.siteSurveysRequestsCreate,
      AppPermissions.siteSurveysRequestsEdit,
      AppPermissions.settingsView,
      AppPermissions.settingsEdit,
      AppPermissions.settingsBackupDatabase,
    },
    'pengawas': {
      AppPermissions.dashboardView,
      AppPermissions.projectsView,
      AppPermissions.progressView,
      AppPermissions.progressCreate,
      AppPermissions.materialsView,
      AppPermissions.materialRequestsView,
      AppPermissions.materialRequestsCreate,
      AppPermissions.materialRequestsEdit,
      AppPermissions.materialRequestsDelete,
      AppPermissions.equipmentsView,
      AppPermissions.documentsView,
      AppPermissions.documentsCreate,
      AppPermissions.reportsView,
      AppPermissions.siteSurveysRequestsView,
      AppPermissions.siteSurveysRequestsCreate,
      AppPermissions.siteSurveysRequestsEdit,
    },
    'logistik': {
      AppPermissions.dashboardView,
      AppPermissions.projectsView,
      AppPermissions.materialsView,
      AppPermissions.materialsCreate,
      AppPermissions.materialsEdit,
      AppPermissions.materialsDelete,
      AppPermissions.materialRequestsView,
      AppPermissions.materialRequestsViewAll,
      AppPermissions.materialRequestsEdit,
      AppPermissions.materialRequestsApprove,
      AppPermissions.equipmentsView,
      AppPermissions.equipmentsCreate,
      AppPermissions.equipmentsEdit,
      AppPermissions.equipmentsDelete,
      AppPermissions.documentsView,
      AppPermissions.reportsView,
    },
    'keuangan': {
      AppPermissions.dashboardView,
      AppPermissions.projectsView,
      AppPermissions.materialRequestsView,
      AppPermissions.materialRequestsEdit,
      AppPermissions.financeView,
      AppPermissions.financeCreate,
      AppPermissions.documentsView,
      AppPermissions.reportsView,
      AppPermissions.reportsExport,
    },
  };
}

class PermissionGuard extends StatelessWidget {
  final String? permission;
  final bool ownerOnly;
  final bool settingsAccess;
  final Widget child;

  const PermissionGuard({
    this.permission,
    this.ownerOnly = false,
    this.settingsAccess = false,
    required this.child,
    super.key,
  });

  bool _isAllowed(Authentication user) {
    return AccessControl.canAccessModule(
      user,
      permission,
      ownerOnly: ownerOnly,
      settingsAccess: settingsAccess,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AppServices.isInitialized) {
      return _buildDeniedScaffold(context);
    }

    return ValueListenableBuilder<Authentication?>(
      valueListenable: AppServices.instance.currentUserNotifier,
      builder: (context, liveUser, _) {
        if (liveUser != null) {
          return _isAllowed(liveUser) ? child : _buildDeniedScaffold(context);
        }
        return _AsyncPermissionGate(
          permission: permission,
          ownerOnly: ownerOnly,
          settingsAccess: settingsAccess,
          deniedBuilder: () => _buildDeniedScaffold(context),
          child: child,
        );
      },
    );
  }

  Scaffold _buildDeniedScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(title: const Text('Akses Ditolak')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0A0F172A),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFF1F2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.lock_outline_rounded,
                      size: 30,
                      color: Color(0xFFE11D48),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1F2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'ERROR 403',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFE11D48),
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    '403 Restricted',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Anda tidak memiliki izin untuk mengakses halaman ini. Hubungi Owner atau Admin Sistem jika memerlukan akses.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Color(0xFF64748B),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.maybePop(context),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text(
                        'Kembali',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1D4ED8),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AsyncPermissionGate extends StatefulWidget {
  final String? permission;
  final bool ownerOnly;
  final bool settingsAccess;
  final Widget Function() deniedBuilder;
  final Widget child;

  const _AsyncPermissionGate({
    required this.permission,
    required this.ownerOnly,
    required this.settingsAccess,
    required this.deniedBuilder,
    required this.child,
  });

  @override
  State<_AsyncPermissionGate> createState() => _AsyncPermissionGateState();
}

class _AsyncPermissionGateState extends State<_AsyncPermissionGate> {
  late final Future<Authentication?> _future = AccessControl.currentUser();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Authentication?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        if (user != null &&
            AccessControl.canAccessModule(
              user,
              widget.permission,
              ownerOnly: widget.ownerOnly,
              settingsAccess: widget.settingsAccess,
            )) {
          return widget.child;
        }
        return widget.deniedBuilder();
      },
    );
  }
}
