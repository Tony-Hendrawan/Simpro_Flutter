import 'package:flutter/material.dart';

import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../../authentication/presentation/pages/authentication_page.dart';

class LogoutCard extends StatefulWidget {
  final Future<int> Function() getPendingCount;
  final Future<void> Function() logout;

  const LogoutCard({
    super.key,
    required this.getPendingCount,
    required this.logout,
  });

  @override
  State<LogoutCard> createState() => _LogoutCardState();
}

class _LogoutCardState extends State<LogoutCard> {
  bool _loggingOut = false;

  Future<void> _showLogoutDialog(BuildContext anchorContext) async {
    final pendingCount = await widget.getPendingCount();
    if (!mounted || !anchorContext.mounted) return;

    final confirmed = await showOriginPopup<bool>(
      anchorContext: anchorContext,
      centerInScreen: true,
      width: 320,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.logout_rounded, color: AppColors.danger, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Konfirmasi Keluar',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              pendingCount > 0
                  ? 'Masih ada $pendingCount item offline di antrean. Antrean tetap tersimpan di perangkat dan akan diunggah saat online & login kembali. Yakin ingin keluar?'
                  : 'Apakah Anda yakin ingin keluar dari akun Anda?',
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.muted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                SpringPressButton(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => Navigator.pop(ctx, false),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Text(
                      'Batal',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SpringPressButton(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => Navigator.pop(ctx, true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.danger,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Keluar',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    final navigator = Navigator.of(context, rootNavigator: true);

    setState(() => _loggingOut = true);
    await widget.logout();
    if (!mounted) return;
    navigator.pushNamedAndRemoveUntil(
      AuthenticationPage.routeName,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (btnCtx) => SpringPressButton(
        enabled: !_loggingOut,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const Key('profile_logout_button'),
            onPressed: _loggingOut ? null : () => _showLogoutDialog(btnCtx),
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
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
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
        ),
      ),
    );
  }
}
