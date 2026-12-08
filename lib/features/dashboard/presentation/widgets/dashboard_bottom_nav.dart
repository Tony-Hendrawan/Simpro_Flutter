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
    return MediaQuery.paddingOf(context).bottom + 78.0;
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

    return RepaintBoundary(
      child: DecoratedBox(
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
                  // Indikator garis atas + kapsul latar aktif yang meluncur mulus antar tab
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedAlign(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment(indicatorAlignX, 0),
                        child: FractionallySizedBox(
                          widthFactor: 1 / items.length,
                          heightFactor: 1.0,
                          child: Column(
                            children: [
                              Container(
                                width: 30,
                                height: 3,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 2),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 280),
                                    curve: Curves.easeOutCubic,
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySoft,
                                      borderRadius: BorderRadius.circular(16),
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
                            onTap: () {
                              if (index != clampedIndex) {
                                HapticFeedback.selectionClick();
                              }
                              onTap(index);
                            },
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

class _ModernNavTabItem extends StatefulWidget {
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
  State<_ModernNavTabItem> createState() => _ModernNavTabItemState();
}

class _ModernNavTabItemState extends State<_ModernNavTabItem> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.isSelected ? widget.activeColor : widget.inactiveColor;

    return Semantics(
      selected: widget.isSelected,
      button: true,
      label: widget.title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: AppColors.primary.withValues(alpha: 0.08),
          highlightColor: Colors.transparent,
          onTapDown: (_) => _setPressed(true),
          onTapCancel: () => _setPressed(false),
          onTapUp: (_) => _setPressed(false),
          onTap: widget.onTap,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutCubic,
            scale: _pressed ? 0.92 : 1.0,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedSlide(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        offset: widget.isSelected
                            ? const Offset(0, -0.06)
                            : Offset.zero,
                        child: AnimatedScale(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutBack,
                          scale: widget.isSelected ? 1.12 : 1.0,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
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
                              widget.isSelected
                                  ? widget.activeIcon
                                  : widget.icon,
                              key: ValueKey(
                                '${widget.title}_${widget.isSelected}',
                              ),
                              size: 22,
                              color: color,
                            ),
                          ),
                        ),
                      ),
                      if (widget.badge > 0)
                        Positioned(
                          right: -9,
                          top: -5,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            transitionBuilder: (child, anim) => ScaleTransition(
                              scale: anim,
                              child: child,
                            ),
                            child: Container(
                              key: ValueKey(widget.badge),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4.5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.danger,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.4,
                                ),
                              ),
                              constraints: const BoxConstraints(minWidth: 16),
                              child: Text(
                                widget.badge > 99 ? '99+' : '${widget.badge}',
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
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    style: DefaultTextStyle.of(context).style.copyWith(
                      fontSize: 11,
                      letterSpacing: 0.1,
                      fontWeight:
                          widget.isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: color,
                    ),
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
