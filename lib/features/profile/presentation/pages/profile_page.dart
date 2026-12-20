import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart' show Left;
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/access_control.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/core_ui.dart';
import '../../../authentication/domain/entities/authentication.dart';
import '../../../authentication/domain/use_cases/get_current_user_use_case.dart';
import '../../../authentication/domain/use_cases/logout_use_case.dart';
import '../../../authentication/domain/use_cases/refresh_profile_use_case.dart';
import '../../../authentication/domain/use_cases/update_password_use_case.dart';
import '../../../authentication/domain/use_cases/update_profile_use_case.dart';
import '../../../dashboard/presentation/widgets/dashboard_bottom_nav.dart';
import '../../../progress/presentation/widgets/progress_modern_chrome.dart';
import '../../../settings/presentation/pages/database_backup_page.dart';
import '../../../settings/presentation/pages/system_settings_page.dart';
import '../../../users/domain/entities/user_permission_config.dart';
import '../blocs/profile_bloc.dart';
import '../widgets/logout_card.dart';
import '../widgets/profile_info_card.dart';
import '../widgets/update_password_card.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  static const String routeName = '/profile';

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.background,
      body: ProfileBody(showBackButton: true),
    );
  }
}

class ProfileBody extends StatefulWidget {
  final bool showBackButton;
  final GlobalKey? headerTourKey;
  final GlobalKey? securityTourKey;
  final GlobalKey? systemTourKey;
  final GlobalKey? actionsTourKey;

  const ProfileBody({
    super.key,
    this.showBackButton = false,
    this.headerTourKey,
    this.securityTourKey,
    this.systemTourKey,
    this.actionsTourKey,
  });

  @override
  State<ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends State<ProfileBody> {
  ProfileBloc? _bloc;
  int _staggerEpoch = 0;

  @override
  void initState() {
    super.initState();
    if (!AppServices.isInitialized) return;
    final repository = AppServices.instance.authRepository;
    _bloc = ProfileBloc(
      getCurrentUser: GetCurrentUserUseCase(repository),
      refreshProfile: RefreshProfileUseCase(repository),
      updateProfile: UpdateProfileUseCase(repository),
      updatePassword: UpdatePasswordUseCase(repository),
      logout: LogoutUseCase(repository),
    )..load();
  }

  @override
  void dispose() {
    _bloc?.close();
    super.dispose();
  }

  Future<void> _openLegalPage(String path) async {
    final uri = Uri.parse(AppConfig.serverOrigin + path);
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Halaman belum dapat dibuka. Periksa konfigurasi server.')),
      );
    }
  }

  Future<void> _refreshProfile() async {
    final bloc = _bloc;
    if (bloc == null) return;
    final res = await bloc.refresh();
    if (!mounted) return;
    res.fold(
      (err) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err), backgroundColor: AppColors.warning),
        );
      },
      (_) => setState(() => _staggerEpoch++),
    );
  }

  void _openMyPermissionsModal(
    Authentication? user, {
    required BuildContext anchorContext,
  }) {
    final perms = user?.permissions ?? const <String>[];
    final isOwner = user?.isOwner ?? false;
    showGeneralDialog<void>(
      context: anchorContext,
      barrierDismissible: true,
      barrierLabel: 'Tutup Hak Akses Saya',
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: AppMotion.resolveDuration(
        anchorContext,
        AppMotion.popupDuration,
      ),
      pageBuilder: (ctx, _, _) => Center(
        child: _PermissionsCenterDialog(
          perms: perms,
          isOwner: isOwner,
        ),
      ),
      transitionBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: AppMotion.easeOut,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bloc = _bloc;
    if (bloc == null) {
      return _buildProfileContent(context, const ProfileState());
    }
    return BlocProvider.value(
      value: bloc,
      child: BlocBuilder<ProfileBloc, ProfileState>(
        builder: (context, state) => _buildProfileContent(context, state),
      ),
    );
  }

  Widget _buildProfileContent(BuildContext context, ProfileState state) {
    final services = AppServices.isInitialized ? AppServices.instance : null;
    final currentUser = state.user;
    final isOffline = state.isOffline;
    final roleColor = profileRoleVisual(currentUser?.role ?? '').$1;
    final showCompanySettings = AccessControl.canAccessModule(
      currentUser,
      AppPermissions.settingsView,
      settingsAccess: true,
    );
    final showBackup =
        (currentUser?.isOwner ?? false) ||
        (currentUser?.can(AppPermissions.settingsBackupDatabase) ?? false);

    return Column(
      children: [
        if (widget.showBackButton)
          ProgressModernHeader(
            eyebrow: 'AKUN SAYA',
            title: 'Profil & Akun',
            backButtonKey: const Key('profile_back_button'),
            onBack: () => Navigator.of(context).pop(),
          )
        else
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.paddingOf(context).top + 14,
              20,
              14,
            ),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AKUN SAYA',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: Color(0xFF1D4ED8),
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Profil & Akun',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _refreshProfile,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                widget.showBackButton
                    ? 28
                    : DashboardBottomNavBar.reservedScrollBottomPadding(context),
              ),
              children: [
                if (isOffline)
                  Container(
                    padding: const EdgeInsets.all(11),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.wifi_off_rounded,
                          size: 18,
                          color: Color(0xFFD97706),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Mode Offline — data profil dimuat dari sesi lokal. Edit Profil & Ubah Sandi dinonaktifkan sementara.',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Container(
                  key: widget.headerTourKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      StaggeredEntrance(
                        index: 0,
                        triggerKey: _staggerEpoch,
                        child: ProfileInfoCard(
                          user: currentUser,
                          isOffline: isOffline,
                          onSave: _bloc != null
                              ? _bloc!.saveProfile
                              : ({required String name, String? email}) async =>
                                    const Left('Layanan belum diinisialisasi.'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      StaggeredEntrance(
                        index: 1,
                        triggerKey: _staggerEpoch,
                        child: services != null
                            ? StreamBuilder<int>(
                                stream: services.outbox.watchCount(),
                                initialData: 0,
                                builder: (_, snap) => _buildMonitorStrip(
                                  roleText: currentUser?.displayRole ?? '-',
                                  roleColor: roleColor,
                                  pendingCount: snap.data ?? 0,
                                ),
                              )
                            : _buildMonitorStrip(
                                roleText: currentUser?.displayRole ?? '-',
                                roleColor: roleColor,
                                pendingCount: 0,
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  key: widget.securityTourKey,
                  child: StaggeredEntrance(
                    index: 2,
                    triggerKey: _staggerEpoch,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSectionLabel('Keamanan & Akun'),
                      _buildCardGroup([
                        _ProfileMenuTile(
                          rowKey: const Key('profile_edit_menu_row'),
                          icon: Icons.person_outline_rounded,
                          accentColor: AppColors.primary,
                          title: 'Edit Profil',
                          subtitle: 'Ubah nama lengkap dan alamat email',
                          enabled: !isOffline,
                          onTap: () => showEditProfileSheet(
                            context,
                            user: currentUser,
                            onSave: _bloc != null
                                ? _bloc!.saveProfile
                                : ({required String name, String? email}) async =>
                                      const Left('Layanan belum diinisialisasi.'),
                          ),
                        ),
                        const Divider(height: 1, indent: 64),
                        _ProfileMenuTile(
                          rowKey: const Key('profile_toggle_password_form'),
                          icon: Icons.lock_outline_rounded,
                          accentColor: const Color(0xFF047857),
                          title: 'Ubah Kata Sandi',
                          subtitle: 'Perbarui keamanan sandi akun Anda',
                          enabled: !isOffline,
                          onTap: () => showUpdatePasswordSheet(
                            context,
                            onSave: _bloc != null
                                ? _bloc!.savePassword
                                : ({
                                    required String currentPassword,
                                    required String newPassword,
                                    required String newPasswordConfirmation,
                                  }) async =>
                                      const Left('Layanan belum diinisialisasi.'),
                          ),
                        ),
                        const Divider(height: 1, indent: 64),
                        Builder(
                          builder: (permCtx) => _ProfileMenuTile(
                            rowKey: const Key('profile_my_permissions_row'),
                            icon: Icons.verified_user_outlined,
                            accentColor: AppColors.primary,
                            title: 'Hak Akses Saya',
                            subtitle:
                                'Lihat daftar modul yang aktif untuk role Anda',
                            onTap: () => _openMyPermissionsModal(
                              currentUser,
                              anchorContext: permCtx,
                            ),
                          ),
                        ),
                      ]),
                    ],
                  ),
                ),
                ),
                if (showCompanySettings || showBackup) ...[
                  const SizedBox(height: 14),
                  Container(
                    key: widget.systemTourKey,
                    child: StaggeredEntrance(
                      index: 3,
                      triggerKey: _staggerEpoch,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSectionLabel('Pengaturan Sistem'),
                        _buildCardGroup([
                          if (showCompanySettings)
                            _ProfileMenuTile(
                              rowKey: const Key('profile_open_company_settings'),
                              icon: Icons.business_outlined,
                              accentColor: const Color(0xFF0F766E),
                              title: 'Identitas Perusahaan',
                              subtitle: 'Logo, nama & kontak kantor',
                              onTap: () => Navigator.pushNamed(
                                context,
                                SystemSettingsPage.routeName,
                              ),
                            ),
                          if (showCompanySettings && showBackup)
                            const Divider(height: 1, indent: 64),
                          if (showBackup)
                            _ProfileMenuTile(
                              rowKey: const Key('profile_open_database_backup'),
                              icon: Icons.cloud_done_outlined,
                              accentColor: const Color(0xFFD97706),
                              title: 'Cadangan Data',
                              subtitle: 'Jadwal & simpan salinan data',
                              onTap: () => Navigator.pushNamed(
                                context,
                                DatabaseBackupPage.routeName,
                              ),
                            ),
                        ]),
                      ],
                    ),
                  ),
                  ),
                ],
                const SizedBox(height: 14),
                Container(
                  key: widget.actionsTourKey,
                  child: StaggeredEntrance(
                    index: 4,
                    triggerKey: _staggerEpoch,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSectionLabel('Sinkronisasi & Aplikasi'),
                      _buildCardGroup([
                        if (services != null)
                          StreamBuilder<int>(
                            stream: services.outbox.watchCount(),
                            initialData: 0,
                            builder: (_, snap) {
                              final count = snap.data ?? 0;
                              return _ProfileMenuTile(
                                rowKey: const Key('profile_outbox_queue_row'),
                                icon: Icons.cloud_sync_rounded,
                                accentColor: count > 0
                                    ? const Color(0xFFD97706)
                                    : const Color(0xFF047857),
                                title: 'Antrean Sinkronisasi Offline',
                                subtitle: count > 0
                                    ? '$count item menunggu koneksi internet'
                                    : 'Semua Data Tersinkron',
                                trailingBadgeCount: count,
                                onTap: () => OutboxQueueSheet.show(context),
                              );
                            },
                          )
                        else
                          _ProfileMenuTile(
                            rowKey: const Key('profile_outbox_queue_row'),
                            icon: Icons.cloud_sync_rounded,
                            accentColor: const Color(0xFF047857),
                            title: 'Antrean Sinkronisasi Offline',
                            subtitle: 'Semua Data Tersinkron',
                            onTap: () => OutboxQueueSheet.show(context),
                          ),
                      ]),
                      const SizedBox(height: 14),
                      _buildSectionLabel('Bantuan & Privasi'),
                      _buildCardGroup([
                        _ProfileMenuTile(
                          rowKey: const Key('profile_privacy_policy_row'),
                          icon: Icons.privacy_tip_outlined,
                          accentColor: AppColors.primary,
                          title: 'Kebijakan Privasi',
                          subtitle:
                              'Cara SIMPRO memproses dan melindungi data Anda',
                          onTap: () => _openLegalPage('/privacy-policy'),
                        ),
                        const Divider(height: 1, indent: 64),
                        _ProfileMenuTile(
                          rowKey: const Key('profile_delete_account_row'),
                          icon: Icons.person_remove_outlined,
                          accentColor: const Color(0xFFB91C1C),
                          title: 'Permintaan Penghapusan Akun',
                          subtitle:
                              'Hubungi administrator untuk menghapus akun atau data',
                          onTap: () => _openLegalPage('/delete-account'),
                        ),
                        const Divider(height: 1, indent: 64),
                        _ProfileMenuTile(
                          rowKey: const Key('profile_support_row'),
                          icon: Icons.support_agent_outlined,
                          accentColor: const Color(0xFF047857),
                          title: 'Support SIMPRO',
                          subtitle: 'Dapatkan bantuan penggunaan aplikasi',
                          onTap: () => _openLegalPage('/support'),
                        ),
                      ]),
                      const SizedBox(height: 14),
                      LogoutCard(
                        getPendingCount: () async =>
                            (await services?.db.pendingOutbox())?.length ?? 0,
                        logout: _bloc != null ? _bloc!.signOut : () async {},
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            isOffline
                                ? Icons.wifi_off_rounded
                                : Icons.cloud_done_outlined,
                            size: 14,
                            color: isOffline
                                ? const Color(0xFFD97706)
                                : const Color(0xFF047857),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isOffline
                                  ? 'Mode Offline • Sistem Informasi Manajemen Proyek V.1.0.0'
                                  : 'Sistem Informasi Manajemen Proyek V.1.0.0',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMonitorStrip({
    required String roleText,
    required Color roleColor,
    required int pendingCount,
  }) {
    Widget cell(String label, String value, Color color) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      key: const Key('profile_monitor_strip'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          cell('Status Akun', 'Aktif', const Color(0xFF047857)),
          const SizedBox(width: 6),
          cell('Role', roleText, roleColor),
          const SizedBox(width: 6),
          cell(
            'Antrean Offline',
            '$pendingCount',
            pendingCount > 0
                ? const Color(0xFFD97706)
                : AppColors.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: AppColors.muted,
        ),
      ),
    );
  }

  Widget _buildCardGroup(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  final Key? rowKey;
  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final int? trailingBadgeCount;
  final bool enabled;
  final VoidCallback onTap;

  const _ProfileMenuTile({
    this.rowKey,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    this.trailingBadgeCount,
    this.enabled = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.5,
      child: SpringPressButton(
        enabled: enabled,
        borderRadius: BorderRadius.zero,
        onTap: enabled ? onTap : null,
        child: Padding(
          key: rowKey,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 20, color: accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if ((trailingBadgeCount ?? 0) > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warningSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$trailingBadgeCount',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.warning,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: Color(0xFF94A3B8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionsCenterDialog extends StatefulWidget {
  final List<String> perms;
  final bool isOwner;

  const _PermissionsCenterDialog({
    required this.perms,
    required this.isOwner,
  });

  @override
  State<_PermissionsCenterDialog> createState() =>
      _PermissionsCenterDialogState();
}

class _PermissionsCenterDialogState extends State<_PermissionsCenterDialog> {
  static const _ownerModules = <String>[
    'dashboard',
    'clients',
    'projects',
    'progress',
    'materials',
    'material_requests',
    'equipments',
    'finance',
    'documents',
    'invoices',
    'reports',
    'users',
    'site-surveys',
    'settings',
  ];

  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final rawItems = widget.isOwner
        ? _ownerModules
            .map(
              (m) => '${UserPermissionConfigData.moduleLabel(m)} (Akses Penuh)',
            )
            .toList()
        : widget.perms.map(UserPermissionConfigData.describe).toList();
    final showSearch = !widget.isOwner && rawItems.length > 8;
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? rawItems
        : rawItems.where((item) => item.toLowerCase().contains(q)).toList();

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: size.height * 0.80,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StaggeredEntrance(
                index: 0,
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Hak Akses Saya',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    SpringPressButton(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.isOwner) ...[
                const SizedBox(height: 12),
                StaggeredEntrance(
                  index: 1,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.verified_user_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Akses Penuh Pemilik Sistem',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Seluruh modul dan fitur operasional terbuka penuh.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (showSearch) ...[
                const SizedBox(height: 12),
                StaggeredEntrance(
                  index: 1,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.ink,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Cari hak akses...',
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF64748B),
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: AppColors.muted,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: AppColors.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (rawItems.isEmpty)
                StaggeredEntrance(
                  index: 1,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 22,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Column(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 28,
                          color: AppColors.muted,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Belum ada hak akses yang ditetapkan untuk akun ini',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.muted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Center(
                    child: Text(
                      'Hak akses tidak ditemukan.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const ClampingScrollPhysics(),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: AppColors.successSoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 15,
                              color: Color(0xFF059669),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              filtered[i],
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              StaggeredEntrance(
                index: 2,
                child: SizedBox(
                  width: double.infinity,
                  child: SpringPressButton(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'Tutup',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
