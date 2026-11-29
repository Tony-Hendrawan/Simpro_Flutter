import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../core/ui/app_components.dart';

class DashboardBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final int unreadNotifications;

  const DashboardBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.unreadNotifications = 0,
  });

  /// Tinggi ruang bawah aman agar konten gulir seluruh tab berhenti bersih
  /// di atas footer glassmorphism tanpa pernah terpotong atau tertutup.
  static double reservedScrollBottomPadding(BuildContext context) {
    return MediaQuery.paddingOf(context).bottom + 98.0;
  }

  static const double _cornerRatio = 0.35;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        title: 'Beranda',
        icon: Icons.dashboard_outlined,
        activeIcon: Icons.dashboard_rounded,
        badge: 0,
      ),
      (
        title: 'Modul',
        icon: Icons.grid_view_outlined,
        activeIcon: Icons.grid_view_rounded,
        badge: 0,
      ),
      (
        title: 'Notifikasi',
        icon: Icons.notifications_outlined,
        activeIcon: Icons.notifications_rounded,
        badge: unreadNotifications,
      ),
      (
        title: 'Profil',
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        badge: 0,
      ),
    ];

    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        bottomInset > 0 ? bottomInset + 8 : 12,
      ),
      child: CustomPaint(
        painter: const _IosGlassFooterPainter(cornerRatio: _cornerRatio),
        child: ClipPath(
          clipper: const _IosGlassFooterClipper(cornerRatio: _cornerRatio),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFF1E3A8A).withValues(alpha: 0.86),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: List.generate(items.length, (index) {
                    final item = items[index];
                    final isSelected = currentIndex == index;
                    final color = isSelected
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.72);

                    return Expanded(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => onTap(index),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? Colors.white.withValues(alpha: 0.22)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(16),
                                    border: isSelected
                                        ? Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.85),
                                            width: 1.25,
                                          )
                                        : null,
                                  ),
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      AnimatedScale(
                                        duration:
                                            const Duration(milliseconds: 200),
                                        curve: Curves.easeOutBack,
                                        scale: isSelected ? 1.07 : 1.0,
                                        child: Icon(
                                          isSelected
                                              ? item.activeIcon
                                              : item.icon,
                                          size: 20,
                                          color: color,
                                        ),
                                      ),
                                      if (item.badge > 0)
                                        Positioned(
                                          right: -8,
                                          top: -5,
                                          child: AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 200,
                                            ),
                                            transitionBuilder: (child, anim) =>
                                                ScaleTransition(
                                              scale: anim,
                                              child: child,
                                            ),
                                            child: Container(
                                              key: ValueKey(item.badge),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 4.5,
                                                vertical: 1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.danger,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: Colors.white,
                                                  width: 1.2,
                                                ),
                                              ),
                                              constraints: const BoxConstraints(
                                                minWidth: 16,
                                              ),
                                              child: Text(
                                                item.badge > 99
                                                    ? '99+'
                                                    : '${item.badge}',
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 8.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: color,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Membentuk kontur dock gaya iOS dengan keempat sisi rata (tanpa lekukan tengah)
/// serta kelengkungan sudut bundar sebesar 35% dari sisi terpendeknya.
Path _buildIosGlassFooterPath(Size size, {required double cornerRatio}) {
  final w = size.width;
  final h = size.height;
  final shortSide = math.min(w, h);
  final r = (shortSide * cornerRatio).clamp(0.0, shortSide * 0.5).toDouble();
  final hInset = r * 0.32;

  return Path()
    ..moveTo(r, 0)
    ..lineTo(w - r, 0)
    ..cubicTo(w - hInset, 0, w, hInset, w, r)
    ..lineTo(w, h - r)
    ..cubicTo(w, h - hInset, w - hInset, h, w - r, h)
    ..lineTo(r, h)
    ..cubicTo(hInset, h, 0, h - hInset, 0, h - r)
    ..lineTo(0, r)
    ..cubicTo(0, hInset, hInset, 0, r, 0)
    ..close();
}

class _IosGlassFooterClipper extends CustomClipper<Path> {
  final double cornerRatio;

  const _IosGlassFooterClipper({required this.cornerRatio});

  @override
  Path getClip(Size size) =>
      _buildIosGlassFooterPath(size, cornerRatio: cornerRatio);

  @override
  bool shouldReclip(covariant _IosGlassFooterClipper oldClipper) =>
      oldClipper.cornerRatio != cornerRatio;
}

class _IosGlassFooterPainter extends CustomPainter {
  final double cornerRatio;

  const _IosGlassFooterPainter({required this.cornerRatio});

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildIosGlassFooterPath(size, cornerRatio: cornerRatio);

    // Bayangan navy korporat lembut senada hero card 16:9
    canvas.drawShadow(
      path.shift(const Offset(0, 8)),
      const Color(0xFF1E3A8A).withValues(alpha: 0.28),
      20,
      true,
    );
    canvas.drawShadow(
      path.shift(const Offset(0, 3)),
      const Color(0xFF0F172A).withValues(alpha: 0.14),
      8,
      true,
    );

    // Bingkai kaca frosted tipis di sekeliling dock navy biru cerah
    final innerGlassRim = Paint()
      ..color = Colors.white.withValues(alpha: 0.32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawPath(path, innerGlassRim);

    final outerBorder = Paint()
      ..color = const Color(0xFF1E3A8A).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;
    canvas.drawPath(path, outerBorder);
  }

  @override
  bool shouldRepaint(covariant _IosGlassFooterPainter oldDelegate) =>
      oldDelegate.cornerRatio != cornerRatio;
}
