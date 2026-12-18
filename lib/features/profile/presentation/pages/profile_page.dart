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

  const ProfileBody({super.key, this.showBackButton = false});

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
    showOriginPopup<void>(
      anchorContext: anchorContext,
      preferBelow: true,
      width: MediaQuery.sizeOf(anchorContext).width - 32,
      maxHeight: MediaQuery.sizeOf(anchorContext).height * 0.48,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hak Akses Saya',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              isOwner
                  ? 'Akun Owner memiliki akses penuh ke seluruh modul sistem.'
                  : 'Daftar fitur yang aktif untuk akun Anda (${perms.length} izin):',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 12),
            if (!isOwner)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.38,
                ),
                child: perms.isEmpty
                    ? const Text(
                        'Belum ada izin khusus yang ditetapkan.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: perms.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 16,
                                color: Color(0xFF047857),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  UserPermissionConfigData.describe(perms[i]),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
          ],
        ),
      ),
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
                const SizedBox(height: 14),
                StaggeredEntrance(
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
                if (showCompanySettings || showBackup) ...[
                  const SizedBox(height: 14),
                  StaggeredEntrance(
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
                              title: 'Info Perusahaan & Website',
                              subtitle:
                                  'Nama aplikasi, logo sidebar, dan profil CV',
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
                              icon: Icons.backup_outlined,
                              accentColor: const Color(0xFFD97706),
                              title: 'Backup Database Google Drive',
                              subtitle: 'Jadwal otomatis & cadangkan MariaDB',
                              onTap: () => Navigator.pushNamed(
                                context,
                                DatabaseBackupPage.routeName,
                              ),
                            ),
                        ]),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                StaggeredEntrance(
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
