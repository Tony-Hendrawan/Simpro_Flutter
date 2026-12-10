import 'package:flutter/material.dart';

import '../../../../core/access_control.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/outbox_queue_sheet.dart';
import '../../../authentication/domain/entities/authentication.dart';
import '../../../dashboard/presentation/widgets/dashboard_bottom_nav.dart';
import '../../../settings/presentation/pages/database_backup_page.dart';
import '../../../settings/presentation/pages/system_settings_page.dart';
import '../widgets/logout_card.dart';
import '../widgets/profile_info_card.dart';
import '../widgets/update_password_card.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  static const String routeName = '/profile';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: AppColors.ink,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Profil & Akun',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.ink,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.border, height: 1),
        ),
      ),
      body: const ProfileBody(),
    );
  }
}

class ProfileBody extends StatefulWidget {
  const ProfileBody({super.key});

  @override
  State<ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends State<ProfileBody> {
  Future<void> _refreshProfile() async {
    if (!AppServices.isInitialized) return;
    await AppServices.instance.authRepository.refreshProfile();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final services = AppServices.isInitialized ? AppServices.instance : null;

    return ColoredBox(
      color: Colors.white,
      child: RefreshIndicator(
        color: const Color(0xFF1D4ED8),
        onRefresh: _refreshProfile,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(
            0,
            14,
            0,
            DashboardBottomNavBar.reservedScrollBottomPadding(context),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Text(
                  'Profil',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (services != null)
                ValueListenableBuilder<Authentication?>(
                  valueListenable: services.currentUserNotifier,
                  builder: (context, _, _) => const ProfileInfoCard(),
                )
              else
                const ProfileInfoCard(),
              const Divider(height: 1, thickness: 1, color: Color(0xFFE2E8F0)),
              if (services != null)
                StreamBuilder<int>(
                  stream: services.outbox.watchCount(),
                  initialData: 0,
                  builder: (context, snap) {
                    final count = snap.data ?? 0;
                    if (count <= 0) return const SizedBox.shrink();
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _CleanProfileMenuRow(
                          index: 0,
                          icon: Icons.cloud_sync_rounded,
                          accentColor: AppColors.warning,
                          title: 'Antrean Sinkronisasi Offline',
                          trailingBadgeCount: count,
                          onTap: () => OutboxQueueSheet.show(context),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          indent: 78,
                          endIndent: 20,
                          color: Color(0xFFE2E8F0),
                        ),
                      ],
                    );
                  },
                ),
              _CleanProfileMenuRow(
                rowKey: const Key('profile_toggle_password_form'),
                index: 1,
                icon: Icons.lock_outline_rounded,
                accentColor: const Color(0xFF1D4ED8),
                title: 'Ubah Kata Sandi',
                onTap: () => showUpdatePasswordSheet(context),
              ),
              if (AccessControl.canAccessModule(
                services?.currentUser,
                AppPermissions.settingsView,
                settingsAccess: true,
              )) ...[
                const Divider(
                  height: 1,
                  thickness: 1,
                  indent: 78,
                  endIndent: 20,
                  color: Color(0xFFE2E8F0),
                ),
                _CleanProfileMenuRow(
                  rowKey: const Key('profile_open_company_settings'),
                  index: 2,
                  icon: Icons.business_outlined,
                  accentColor: const Color(0xFF0F766E),
                  title: 'Info Perusahaan & Website',
                  onTap: () => Navigator.pushNamed(
                    context,
                    SystemSettingsPage.routeName,
                  ),
                ),
              ],
              if (AccessControl.isUserOwner(services?.currentUser) ||
                  AccessControl.isUserAdminSystem(services?.currentUser)) ...[
                const Divider(
                  height: 1,
                  thickness: 1,
                  indent: 78,
                  endIndent: 20,
                  color: Color(0xFFE2E8F0),
                ),
                _CleanProfileMenuRow(
                  rowKey: const Key('profile_open_database_backup'),
                  index: 3,
                  icon: Icons.backup_outlined,
                  accentColor: const Color(0xFFB45309),
                  title: 'Backup Database Google Drive',
                  onTap: () => Navigator.pushNamed(
                    context,
                    DatabaseBackupPage.routeName,
                  ),
                ),
              ],
              const Divider(
                height: 1,
                thickness: 1,
                indent: 78,
                endIndent: 20,
                color: Color(0xFFE2E8F0),
              ),
              const LogoutCard(),
              const Padding(
                padding: EdgeInsets.only(top: 8, bottom: 16),
                child: Text(
                  'SIMPRO Mobile',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.subtle,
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

class _CleanProfileMenuRow extends StatefulWidget {
  final Key? rowKey;
  final int index;
  final IconData icon;
  final Color accentColor;
  final String title;
  final int? trailingBadgeCount;
  final VoidCallback onTap;

  const _CleanProfileMenuRow({
    this.rowKey,
    required this.index,
    required this.icon,
    required this.accentColor,
    required this.title,
    this.trailingBadgeCount,
    required this.onTap,
  });

  @override
  State<_CleanProfileMenuRow> createState() => _CleanProfileMenuRowState();
}

class _CleanProfileMenuRowState extends State<_CleanProfileMenuRow> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final revealMs = 180 + (widget.index.clamp(0, 6) * 26);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: revealMs),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - t)),
            child: child,
          ),
        );
      },
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          child: Material(
            color: Colors.white,
            child: InkWell(
              key: widget.rowKey,
              onTap: widget.onTap,
              splashColor: const Color(0xFF1D4ED8).withValues(alpha: 0.06),
              highlightColor: const Color(0xFF1D4ED8).withValues(alpha: 0.03),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: widget.accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        widget.icon,
                        size: 22,
                        color: widget.accentColor,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                    if ((widget.trailingBadgeCount ?? 0) > 0) ...[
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
                          '${widget.trailingBadgeCount}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.warning,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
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
          ),
        ),
      ),
    );
  }
}
