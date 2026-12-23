import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'app_components.dart';

/// Standar konstanta dan utilitas motion SIMPRO.
class AppMotion {
  AppMotion._();

  static const Curve easeOut = Curves.easeOutCubic;
  static const Duration popupDuration = Duration(milliseconds: 250);
  static const Duration revealDuration = Duration(milliseconds: 260);
  static const int staggerStepMs = 50;
  static const int maxStaggerItems = 7;

  static const SpringDescription pressSpring = SpringDescription(
    mass: 1.0,
    stiffness: 520.0,
    damping: 24.0,
  );

  static bool isReducedMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  static Duration resolveDuration(BuildContext context, Duration normal) {
    if (isReducedMotion(context)) {
      return const Duration(milliseconds: 80);
    }
    return normal;
  }

  static Duration resolveStaggerDelay(BuildContext context, int index) {
    final clamped = index.clamp(0, maxStaggerItems);
    if (isReducedMotion(context)) {
      return Duration(milliseconds: clamped * 10);
    }
    return Duration(milliseconds: clamped * staggerStepMs);
  }
}

/// Efek tekan premium: scale 0.96 saat ditekan dan kembali dengan spring physics.
class SpringPressButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final bool enabled;
  final double pressedScale;

  const SpringPressButton({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.enabled = true,
    this.pressedScale = 0.96,
  });

  @override
  State<SpringPressButton> createState() => _SpringPressButtonState();
}

class _SpringPressButtonState extends State<SpringPressButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this, value: 1.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent _) {
    if (!widget.enabled) return;
    final duration = AppMotion.isReducedMotion(context)
        ? const Duration(milliseconds: 45)
        : const Duration(milliseconds: 85);
    _controller.animateTo(
      widget.pressedScale,
      duration: duration,
      curve: AppMotion.easeOut,
    );
  }

  void _handlePointerRelease() {
    if (!widget.enabled) return;
    if (AppMotion.isReducedMotion(context)) {
      _controller.animateTo(
        1.0,
        duration: const Duration(milliseconds: 70),
        curve: AppMotion.easeOut,
      );
      return;
    }
    final simulation = SpringSimulation(
      AppMotion.pressSpring,
      _controller.value,
      1.0,
      0.0,
    );
    _controller.animateWith(simulation);
  }

  @override
  Widget build(BuildContext context) {
    final content = widget.onTap != null
        ? Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: widget.borderRadius,
              onTap: widget.enabled ? widget.onTap : null,
              child: widget.child,
            ),
          )
        : widget.child;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      onPointerUp: (_) => _handlePointerRelease(),
      onPointerCancel: (_) => _handlePointerRelease(),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) => Transform.scale(
          scale: _controller.value,
          child: child,
        ),
        child: content,
      ),
    );
  }
}

/// Animasi masuk bertahap (fade + slide naik tipis 10px) dengan jeda 50ms/item.
class StaggeredEntrance extends StatefulWidget {
  final int index;
  final Widget child;
  final Object? triggerKey;
  final double slideOffset;

  const StaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
    this.triggerKey,
    this.slideOffset = 10.0,
  });

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curved;
  Timer? _delayTimer;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.revealDuration,
    );
    _curved = CurvedAnimation(parent: _controller, curve: AppMotion.easeOut);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = AppMotion.resolveDuration(
      context,
      AppMotion.revealDuration,
    );
    if (!_initialized) {
      _initialized = true;
      _scheduleStart();
    }
  }

  @override
  void didUpdateWidget(covariant StaggeredEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.triggerKey != widget.triggerKey) {
      _scheduleStart();
    }
  }

  void _scheduleStart() {
    _delayTimer?.cancel();
    _controller.value = 0.0;
    final delay = AppMotion.resolveStaggerDelay(context, widget.index);
    if (delay == Duration.zero) {
      if (mounted) _controller.forward(from: 0.0);
      return;
    }
    _delayTimer = Timer(delay, () {
      if (mounted) {
        _controller.forward(from: 0.0);
      }
    });
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curved,
      builder: (context, child) {
        final t = _curved.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, widget.slideOffset * (1.0 - t)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Menampilkan popup/menu/dialog ringan yang muncul dari tombol asal (250ms, easeOutCubic).
Future<T?> showOriginPopup<T>({
  required BuildContext anchorContext,
  required WidgetBuilder builder,
  bool useBackdropDim = true,
  bool centerInScreen = false,
  bool preferBelow = false,
  double? width,
  double? maxHeight,
  EdgeInsets screenPadding = const EdgeInsets.all(16),
  BorderRadius borderRadius = const BorderRadius.all(Radius.circular(15)),
}) {
  final anchorBox = anchorContext.findRenderObject() as RenderBox?;
  final overlayBox =
      Navigator.of(anchorContext).overlay?.context.findRenderObject()
          as RenderBox?;

  Rect anchorRect;
  if (anchorBox != null &&
      anchorBox.hasSize &&
      overlayBox != null &&
      overlayBox.hasSize) {
    final topLeft = anchorBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    anchorRect = topLeft & anchorBox.size;
  } else {
    final size = MediaQuery.sizeOf(anchorContext);
    anchorRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 3),
      width: 48,
      height: 48,
    );
  }

  final duration = AppMotion.resolveDuration(
    anchorContext,
    AppMotion.popupDuration,
  );

  return Navigator.of(anchorContext).push<T>(
    OriginPopupRoute<T>(
      anchorRect: anchorRect,
      builder: builder,
      duration: duration,
      useBackdropDim: useBackdropDim,
      centerInScreen: centerInScreen,
      preferBelow: preferBelow,
      width: width,
      maxHeight: maxHeight,
      screenPadding: screenPadding,
      borderRadius: borderRadius,
    ),
  );
}

class OriginPopupRoute<T> extends PopupRoute<T> {
  final Rect anchorRect;
  final WidgetBuilder builder;
  final Duration duration;
  final bool useBackdropDim;
  final bool centerInScreen;
  final bool preferBelow;
  final double? width;
  final double? maxHeight;
  final EdgeInsets screenPadding;
  final BorderRadius borderRadius;

  OriginPopupRoute({
    required this.anchorRect,
    required this.builder,
    required this.duration,
    this.useBackdropDim = true,
    this.centerInScreen = false,
    this.preferBelow = false,
    this.width,
    this.maxHeight,
    this.screenPadding = const EdgeInsets.all(16),
    this.borderRadius = const BorderRadius.all(Radius.circular(15)),
  });

  @override
  Color? get barrierColor => useBackdropDim
      ? const Color(0xFF0F172A).withValues(alpha: 0.16)
      : Colors.transparent;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Tutup';

  @override
  Duration get transitionDuration => duration;

  @override
  Duration get reverseTransitionDuration => Duration(
    milliseconds: (duration.inMilliseconds * 0.8).round().clamp(60, 220),
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final media = MediaQuery.of(context);
    final screenSize = media.size;
    final topInset = media.padding.top + screenPadding.top;
    final bottomInset = media.padding.bottom + screenPadding.bottom;
    final availableWidth =
        (screenSize.width - screenPadding.left - screenPadding.right).clamp(
          180.0,
          560.0,
        );
    final resolvedWidth = (width ?? availableWidth).clamp(180.0, availableWidth);
    final resolvedMaxHeight =
        maxHeight ?? (screenSize.height - topInset - bottomInset) * 0.72;

    return SafeArea(
      child: CustomSingleChildLayout(
        delegate: _OriginPopupLayoutDelegate(
          anchorRect: anchorRect,
          preferredWidth: resolvedWidth,
          screenPadding: screenPadding,
          centerInScreen: centerInScreen,
          preferBelow: preferBelow,
        ),
        child: _OriginPopupAnimatedCard(
          animation: animation,
          anchorRect: anchorRect,
          preferredWidth: resolvedWidth,
          maxHeight: resolvedMaxHeight,
          borderRadius: borderRadius,
          centerInScreen: centerInScreen,
          preferBelow: preferBelow,
          child: builder(context),
        ),
      ),
    );
  }
}

class _OriginPopupLayoutDelegate extends SingleChildLayoutDelegate {
  final Rect anchorRect;
  final double preferredWidth;
  final EdgeInsets screenPadding;
  final bool centerInScreen;
  final bool preferBelow;

  _OriginPopupLayoutDelegate({
    required this.anchorRect,
    required this.preferredWidth,
    required this.screenPadding,
    this.centerInScreen = false,
    this.preferBelow = false,
  });

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final maxH = preferBelow
        ? (constraints.maxHeight - anchorRect.bottom - screenPadding.bottom - 8)
              .clamp(140.0, constraints.maxHeight)
        : (constraints.maxHeight - screenPadding.vertical).clamp(
            120.0,
            constraints.maxHeight,
          );
    return BoxConstraints(
      minWidth: 160,
      maxWidth: preferredWidth.clamp(160.0, constraints.maxWidth),
      maxHeight: maxH,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    if (centerInScreen) {
      final dx = ((size.width - childSize.width) / 2).clamp(
        screenPadding.left,
        (size.width - childSize.width - screenPadding.right).clamp(
          screenPadding.left,
          size.width,
        ),
      );
      final dy = ((size.height - childSize.height) / 2).clamp(
        screenPadding.top,
        (size.height - childSize.height - screenPadding.bottom).clamp(
          screenPadding.top,
          size.height,
        ),
      );
      return Offset(dx, dy);
    }

    double dx = anchorRect.left;
    if (anchorRect.width < 120) {
      dx = anchorRect.right - childSize.width;
      if (anchorRect.left + childSize.width <=
              size.width - screenPadding.right &&
          anchorRect.center.dx < size.width * 0.5) {
        dx = anchorRect.left;
      }
    } else {
      dx = anchorRect.center.dx - (childSize.width / 2);
    }
    dx = dx.clamp(
      screenPadding.left,
      (size.width - childSize.width - screenPadding.right).clamp(
        screenPadding.left,
        size.width,
      ),
    );

    final spaceBelow = size.height - anchorRect.bottom - screenPadding.bottom;
    final spaceAbove = anchorRect.top - screenPadding.top;
    double dy;
    if (preferBelow || spaceBelow >= childSize.height || spaceBelow >= spaceAbove) {
      dy = anchorRect.bottom + 6;
    } else {
      dy = anchorRect.top - childSize.height - 6;
    }
    dy = dy.clamp(
      screenPadding.top,
      (size.height - childSize.height - screenPadding.bottom).clamp(
        screenPadding.top,
        size.height,
      ),
    );
    return Offset(dx, dy);
  }

  @override
  bool shouldRelayout(covariant _OriginPopupLayoutDelegate oldDelegate) {
    return oldDelegate.anchorRect != anchorRect ||
        oldDelegate.preferredWidth != preferredWidth ||
        oldDelegate.centerInScreen != centerInScreen ||
        oldDelegate.preferBelow != preferBelow;
  }
}

class _OriginPopupAnimatedCard extends StatelessWidget {
  final Animation<double> animation;
  final Rect anchorRect;
  final double preferredWidth;
  final double maxHeight;
  final BorderRadius borderRadius;
  final bool centerInScreen;
  final bool preferBelow;
  final Widget child;

  const _OriginPopupAnimatedCard({
    required this.animation,
    required this.anchorRect,
    required this.preferredWidth,
    required this.maxHeight,
    required this.borderRadius,
    this.centerInScreen = false,
    this.preferBelow = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final alignX = centerInScreen
        ? 0.0
        : (anchorRect.width >= 120
              ? 0.0
              : (anchorRect.center.dx < screenSize.width * 0.45
                    ? -0.85
                    : (anchorRect.center.dx > screenSize.width * 0.55
                          ? 0.85
                          : 0.0)));
    final alignY = centerInScreen
        ? 0.0
        : (preferBelow
              ? -0.95
              : (anchorRect.center.dy < screenSize.height * 0.55
                    ? -0.95
                    : 0.95));

    final curved = CurvedAnimation(parent: animation, curve: AppMotion.easeOut);
    final scale = Tween<double>(begin: 0.85, end: 1.0).animate(curved);

    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: scale,
        alignment: Alignment(alignX, alignY),
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: preferredWidth,
            constraints: BoxConstraints(maxHeight: maxHeight),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: borderRadius,
              border: Border.all(color: AppColors.border, width: 1),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(borderRadius: borderRadius, child: child),
          ),
        ),
      ),
    );
  }
}

/// Mengizinkan stretch di atas untuk SliverAppBar, namun membatasi keras di batas bawah.
class TopStretchBottomClampPhysics extends BouncingScrollPhysics {
  const TopStretchBottomClampPhysics({super.parent});

  @override
  TopStretchBottomClampPhysics applyTo(ScrollPhysics? ancestor) {
    return TopStretchBottomClampPhysics(parent: buildParent(ancestor));
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    if (position.pixels < value &&
        position.maxScrollExtent <= position.pixels) {
      return value - position.pixels;
    }
    if (position.pixels <= position.maxScrollExtent &&
        position.maxScrollExtent < value) {
      return value - position.maxScrollExtent;
    }
    return super.applyBoundaryConditions(position, value);
  }
}

/// Transisi halaman global (250ms, fade + slide tipis, kurva easeOutCubic).
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  @override
  Duration get transitionDuration => AppMotion.popupDuration;

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 210);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (route.isFirst) return child;
    final curved = CurvedAnimation(parent: animation, curve: AppMotion.easeOut);
    final slide = Tween<Offset>(
      begin: const Offset(0.035, 0),
      end: Offset.zero,
    ).animate(curved);

    return FadeTransition(
      opacity: curved,
      child: SlideTransition(position: slide, child: child),
    );
  }
}

/// Shimmer skeleton reusable bernuansa abu-biru lembut untuk semua halaman fitur.
class AppShimmerSkeleton extends StatefulWidget {
  final int itemCount;

  const AppShimmerSkeleton({super.key, this.itemCount = 4});

  @override
  State<AppShimmerSkeleton> createState() => _AppShimmerSkeletonState();
}

class _AppShimmerSkeletonState extends State<AppShimmerSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final shimmerColor = Color.lerp(
          const Color(0xFFEEF2F9),
          const Color(0xFFF8FAFC),
          Curves.easeInOut.transform(_controller.value),
        )!;

        return Column(
          children: List.generate(
            widget.itemCount,
            (index) => Container(
              margin: EdgeInsets.only(
                bottom: index == widget.itemCount - 1 ? 0 : 12,
              ),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 13,
                    width: 150,
                    decoration: BoxDecoration(
                      color: shimmerColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    height: 11,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: shimmerColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 11,
                    width: 180,
                    decoration: BoxDecoration(
                      color: shimmerColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
