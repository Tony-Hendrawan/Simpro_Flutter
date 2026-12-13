import 'package:flutter/material.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../../authentication/presentation/pages/authentication_page.dart';

class LogoutCard extends StatefulWidget {
  const LogoutCard({super.key});

  @override
  State<LogoutCard> createState() => _LogoutCardState();
}

class _LogoutCardState extends State<LogoutCard> {
  bool _loggingOut = false;

  Future<void> _showLogoutDialog() async {
    final pendingCount = AppServices.isInitialized
        ? (await AppServices.instance.db.pendingOutbox()).length
        : 0;
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: AppColors.danger, size: 22),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Konfirmasi Keluar',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          pendingCount > 0
              ? 'Masih ada $pendingCount item offline di antrean. Antrean tetap tersimpan di perangkat dan akan diunggah saat online & login kembali. Yakin ingin keluar?'
              : 'Apakah Anda yakin ingin keluar dari akun Anda?',
          style: const TextStyle(fontSize: 13, color: AppColors.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Keluar',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final navigator = Navigator.of(context, rootNavigator: true);

    setState(() => _loggingOut = true);
    if (AppServices.isInitialized) {
      await AppServices.instance.authRepository.logout();
    }
    if (!mounted) return;
    navigator.pushNamedAndRemoveUntil(
      AuthenticationPage.routeName,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        key: const Key('profile_logout_button'),
        onPressed: _loggingOut ? null : _showLogoutDialog,
        icon: _loggingOut
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFFDC2626),
                ),
              )
            : const Icon(Icons.logout_rounded, size: 18),
        label: Text(
          _loggingOut ? 'Mengeluarkan...' : 'Keluar dari Akun',
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFDC2626),
          backgroundColor: const Color(0xFFFEF2F2),
          side: const BorderSide(color: Color(0xFFFECACA)),
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }
}
