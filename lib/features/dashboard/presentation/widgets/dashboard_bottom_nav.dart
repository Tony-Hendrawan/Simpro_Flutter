import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  /// di atas footer navigasi tanpa pernah terpotong atau tertutup.
  static double reservedScrollBottomPadding(BuildContext context) {
    return MediaQuery.paddingOf(context).bottom + 76.0;
  }

  static const Color _inactiveColor = Color(0xFF64748B);
  static const Color _borderColor = Color(0xFFE2E8F0);
  static const double _topCornerRadius = 22.0;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        title: 'Beranda',
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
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
    final clampedIndex = currentIndex.clamp(0, items.length - 1);
    final indicatorAlignX =
        -1.0 + (2.0 * clampedIndex / (items.length - 1));

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(_topCornerRadius),
        ),
        border: Border.all(
          color: _borderColor,
          width: 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(_topCornerRadius),
        ),
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset > 0 ? bottomInset : 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Indikator garis atas aktif yang meluncur halus mengikuti tab
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox(
                  height: 3,
                  child: AnimatedAlign(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment(indicatorAlignX, 0),
                    child: FractionallySizedBox(
                      widthFactor: 1 / items.length,
                      child: Center(
                        child: Container(
                          width: 28,
                          height: 3,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                child: Row(
                  children: List.generate(items.length, (index) {
                    final item = items[index];
                    final isSelected = clampedIndex == index;
                    final color =
                        isSelected ? AppColors.primary : _inactiveColor;

                    return Expanded(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          splashColor: AppColors.primarySoft,
                          highlightColor:
                              AppColors.primarySoft.withValues(alpha: 0.6),
                          onTap: () {
                            if (index != clampedIndex) {
                              HapticFeedback.selectionClick();
                            }
                            onTap(index);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 240),
                                  curve: Curves.easeOutCubic,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isSelected ? 16 : 12,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primarySoft
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      AnimatedScale(
                                        duration:
                                            const Duration(milliseconds: 220),
                                        curve: Curves.easeOutBack,
                                        scale: isSelected ? 1.1 : 1.0,
                                        child: AnimatedSwitcher(
                                          duration:
                                              const Duration(milliseconds: 220),
                                          transitionBuilder: (child, anim) =>
                                              FadeTransition(
                                            opacity: anim,
                                            child: child,
                                          ),
                                          child: Icon(
                                            isSelected
                                                ? item.activeIcon
                                                : item.icon,
                                            key: ValueKey(
                                              '${item.title}_$isSelected',
                                            ),
                                            size: 22,
                                            color: color,
                                          ),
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
                                                  width: 1.4,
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
                                const SizedBox(height: 3),
                                AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutCubic,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: color,
                                  ),
                                  child: Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
            ],
          ),
        ),
      ),
    );
  }
}
