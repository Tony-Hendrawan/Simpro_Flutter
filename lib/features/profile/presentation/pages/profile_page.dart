import 'package:flutter/material.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/outbox_queue_sheet.dart';
import '../../../../core/ui/server_settings_dialog.dart';
import '../../../authentication/domain/entities/authentication.dart';
import '../../../dashboard/presentation/widgets/dashboard_bottom_nav.dart';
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
        backgroundColor: Colors.white,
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
  @override
  Widget build(BuildContext context) {
    final services = AppServices.isInitialized ? AppServices.instance : null;

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEEF4FD), AppColors.background],
          stops: [0.0, 0.36],
        ),
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          DashboardBottomNavBar.reservedScrollBottomPadding(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (services != null)
              ValueListenableBuilder<Authentication?>(
                valueListenable: services.currentUserNotifier,
                builder: (context, _, _) => const ProfileInfoCard(),
              )
            else
              const ProfileInfoCard(),
            const SizedBox(height: 14),
            _AppToolsCard(
              onServerUpdated: () {
                if (mounted) setState(() {});
              },
            ),
            const SizedBox(height: 14),
            const UpdatePasswordCard(),
            const SizedBox(height: 14),
            const LogoutCard(),
          ],
        ),
      ),
    );
  }
}

class _AppToolsCard extends StatelessWidget {
  final VoidCallback onServerUpdated;

  const _AppToolsCard({required this.onServerUpdated});

  @override
  Widget build(BuildContext context) {
    final services = AppServices.isInitialized ? AppServices.instance : null;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFDCE6F4)),
        ),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              'Koneksi & Sinkronisasi',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.muted,
              ),
            ),
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 4,
            ),
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.dns_rounded,
                size: 19,
                color: AppColors.primary,
              ),
            ),
            title: const Text(
              'Alamat Server API',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              AppConfig.baseUrl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.subtle,
            ),
            onTap: () async {
              await ServerSettingsDialog.show(context);
              if (context.mounted) onServerUpdated();
            },
          ),
          if (services != null) ...[
            const Divider(
              height: 1,
              indent: 64,
              endIndent: 14,
              color: Color(0xFFF1F5F9),
            ),
            StreamBuilder<int>(
              stream: services.outbox.watchCount(),
              initialData: 0,
              builder: (context, snap) {
                final count = snap.data ?? 0;
                final hasPending = count > 0;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: hasPending
                          ? AppColors.warningSoft
                          : AppColors.successSoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.cloud_sync_rounded,
                      size: 19,
                      color: hasPending ? AppColors.warning : AppColors.success,
                    ),
                  ),
                  title: const Text(
                    'Antrean Sinkronisasi Offline',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    hasPending
                        ? '$count data menunggu/gagal sinkronisasi'
                        : 'Semua laporan sudah tersinkronisasi',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: hasPending ? AppColors.warning : AppColors.muted,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.subtle,
                  ),
                  onTap: () => OutboxQueueSheet.show(context),
                );
              },
            ),
          ],
        ],
        ),
      ),
    );
  }
}
