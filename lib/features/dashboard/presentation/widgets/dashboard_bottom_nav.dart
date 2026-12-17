import 'package:flutter/material.dart';

import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';

class DashboardBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final int unreadNotifications;
  final int offlineQueueCount;

  const DashboardBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.unreadNotifications = 0,
    this.offlineQueueCount = 0,
  });

  /// Tinggi ruang bawah aman agar konten gulir seluruh tab berhenti rapat
  /// di atas footer navigasi tanpa ruang kosong berlebih.
  static double reservedScrollBottomPadding(BuildContext context) {
    return 16.0;
  }

  static const Color _inactiveColor = AppColors.iconDefault;
  static const Color _borderColor = AppColors.border;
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
        badge: offlineQueueCount,
      ),
    ];

    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final clampedIndex = currentIndex.clamp(0, items.length - 1);
    final indicatorAlignX =
        -1.0 + (2.0 * clampedIndex / (items.length - 1));

    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(_topCornerRadius),
          ),
          border: Border.all(
            color: _borderColor,
            width: 1,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0D0F172A),
              blurRadius: 18,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(_topCornerRadius),
          ),
          child: Padding(
            padding: EdgeInsets.only(bottom: bottomInset > 0 ? bottomInset : 8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Stack(
                children: [
                  // Kapsul latar aktif (#EFF6FF) yang meluncur halus di belakang ikon & label (flat, tanpa garis atas)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedAlign(
                        duration: const Duration(milliseconds: 160),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment(indicatorAlignX, 0),
                        child: FractionallySizedBox(
                          widthFactor: 1 / items.length,
                          heightFactor: 1.0,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              curve: Curves.easeOutCubic,
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Baris 4 tab dengan area sentuh ergonomis dan umpan balik tekan
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 2),
                    child: Row(
                      children: List.generate(items.length, (index) {
                        final item = items[index];
                        final isSelected = clampedIndex == index;
                        return Expanded(
                          child: _ModernNavTabItem(
                            title: item.title,
                            icon: item.icon,
                            activeIcon: item.activeIcon,
                            badge: item.badge,
                            isSelected: isSelected,
                            activeColor: AppColors.primary,
                            inactiveColor: _inactiveColor,
                            onTap: () => onTap(index),
                          ),
                        );
                      }),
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

class _ModernNavTabItem extends StatelessWidget {
  final String title;
  final IconData icon;
  final IconData activeIcon;
  final int badge;
  final bool isSelected;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;

  const _ModernNavTabItem({
    required this.title,
    required this.icon,
    required this.activeIcon,
    required this.badge,
    required this.isSelected,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? activeColor : inactiveColor;

    return Semantics(
      selected: isSelected,
      button: true,
      label: title,
      child: SpringPressButton(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedSlide(
                    duration: AppMotion.resolveDuration(
                      context,
                      const Duration(milliseconds: 180),
                    ),
                    curve: AppMotion.easeOut,
                    offset: isSelected ? const Offset(0, -0.05) : Offset.zero,
                    child: AnimatedScale(
                      duration: AppMotion.resolveDuration(
                        context,
                        const Duration(milliseconds: 180),
                      ),
                      curve: AppMotion.easeOut,
                      scale: isSelected ? 1.08 : 1.0,
                      child: AnimatedSwitcher(
                        duration: AppMotion.resolveDuration(
                          context,
                          const Duration(milliseconds: 140),
                        ),
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: ScaleTransition(
                            scale: Tween<double>(
                              begin: 0.88,
                              end: 1.0,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: Icon(
                          isSelected ? activeIcon : icon,
                          key: ValueKey('${title}_$isSelected'),
                          size: 22,
                          color: color,
                        ),
                      ),
                    ),
                  ),
                  if (badge > 0)
                    Positioned(
                      right: -9,
                      top: -5,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 140),
                        transitionBuilder: (child, anim) =>
                            ScaleTransition(scale: anim, child: child),
                        child: Container(
                          key: ValueKey(badge),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4.5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.danger,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.surface,
                                  width: 1.4,
                                ),
                              ),
                              constraints: const BoxConstraints(minWidth: 16),
                              child: Text(
                                badge > 99 ? '99+' : '$badge',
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
                  const SizedBox(height: 4),
                  AnimatedDefaultTextStyle(
                    duration: AppMotion.resolveDuration(
                      context,
                      const Duration(milliseconds: 200),
                    ),
                    curve: AppMotion.easeOut,
                    style: DefaultTextStyle.of(context).style.copyWith(
                      fontSize: 11,
                      letterSpacing: 0.1,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: color,
                    ),
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
  }
}
