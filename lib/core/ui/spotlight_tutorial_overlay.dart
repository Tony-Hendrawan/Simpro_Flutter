import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_components.dart';
import 'app_motion.dart';

/// Satu langkah sorotan pada tutorial spotlight ala Duolingo.
class SpotlightStep {
  final GlobalKey targetKey;
  final IconData icon;
  final String title;
  final String description;
  final EdgeInsets padding;
  final double borderRadius;
  final Future<void> Function()? onBeforeShow;

  const SpotlightStep({
    required this.targetKey,
    required this.icon,
    required this.title,
    required this.description,
    this.padding = const EdgeInsets.all(6),
    this.borderRadius = 14,
    this.onBeforeShow,
  });
}

/// Utilitas & widget overlay tutorial spotlight ringan (60fps, tanpa blur berat).
class SpotlightTutorialOverlay {
  SpotlightTutorialOverlay._();

  /// Pemutaran otomatis panduan saat halaman dibuka. Dapat dimatikan pada
  /// pengujian otomatis agar overlay tidak menutupi/menggandakan teks halaman.
  /// Pemanggilan manual (`force: true`) tetap berfungsi.
  static bool autoShowEnabled = true;

  static String _prefKey(String storageKey, String? userId) {
    final suffix = (userId == null || userId.isEmpty) ? 'anon' : userId;
    return 'spotlight_hidden_${storageKey}_$suffix';
  }

  static Future<bool> isHidden(String storageKey, {String? userId}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefKey(storageKey, userId)) ?? false;
  }

  static Future<void> setHidden(
    String storageKey,
    bool hidden, {
    String? userId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey(storageKey, userId), hidden);
  }

  static Future<void> show(
    BuildContext context, {
    required String storageKey,
    required List<SpotlightStep> steps,
    String? userId,
    bool force = false,
    VoidCallback? onDone,
  }) async {
    if (steps.isEmpty) return;
    if (!force && !autoShowEnabled) return;
    if (!force && await isHidden(storageKey, userId: userId)) return;
    if (!context.mounted) return;

    final candidateSteps = steps
        .where((s) => s.targetKey.currentContext != null || s.onBeforeShow != null)
        .toList();
    if (candidateSteps.isEmpty) return;

    final overlay = Overlay.of(context, rootOverlay: true);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _SpotlightOverlayView(
        steps: candidateSteps,
        storageKey: storageKey,
        userId: userId,
        onFinish: () {
          entry.remove();
          onDone?.call();
        },
      ),
    );
    overlay.insert(entry);
  }
}

class _SpotlightOverlayView extends StatefulWidget {
  final List<SpotlightStep> steps;
  final String storageKey;
  final String? userId;
  final VoidCallback onFinish;

  const _SpotlightOverlayView({
    required this.steps,
    required this.storageKey,
    required this.userId,
    required this.onFinish,
  });

  @override
  State<_SpotlightOverlayView> createState() => _SpotlightOverlayViewState();
}

class _SpotlightOverlayViewState extends State<_SpotlightOverlayView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fadeCtrl;
  int _index = 0;
  bool _dontShowAgain = false;
  bool _switching = false;
  Rect? _lastRect;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: AppMotion.popupDuration,
    )..forward();
    final first = widget.steps.first;
    if (first.onBeforeShow != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await first.onBeforeShow!.call();
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    super.dispose();
  }

  Rect _measureTarget(SpotlightStep step, Size screenSize) {
    final ctx = step.targetKey.currentContext;
    final box = ctx?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) {
      return Rect.fromCenter(
        center: Offset(screenSize.width / 2, screenSize.height / 3),
        width: 120,
        height: 44,
      );
    }
    final topLeft = box.localToGlobal(Offset.zero);
    final raw = topLeft & box.size;
    final padded = Rect.fromLTRB(
      raw.left - step.padding.left,
      raw.top - step.padding.top,
      raw.right + step.padding.right,
      raw.bottom + step.padding.bottom,
    );
    return Rect.fromLTRB(
      padded.left.clamp(6.0, screenSize.width - 12.0),
      padded.top.clamp(6.0, screenSize.height - 12.0),
      padded.right.clamp(12.0, screenSize.width - 6.0),
      padded.bottom.clamp(12.0, screenSize.height - 6.0),
    );
  }

  Future<void> _close({required bool persistIfChecked}) async {
    if (persistIfChecked && _dontShowAgain) {
      await SpotlightTutorialOverlay.setHidden(
        widget.storageKey,
        true,
        userId: widget.userId,
      );
    }
    if (!mounted) return;
    await _fadeCtrl.reverse();
    widget.onFinish();
  }

  Future<void> _next() async {
    if (_switching) return;
    var candidate = _index + 1;
    if (candidate >= widget.steps.length) {
      await _close(persistIfChecked: true);
      return;
    }

    setState(() => _switching = true);
    try {
      while (candidate < widget.steps.length) {
        final nextStep = widget.steps[candidate];
        if (nextStep.onBeforeShow != null) {
          await nextStep.onBeforeShow!.call();
          if (!mounted) return;
          await WidgetsBinding.instance.endOfFrame;
          if (!mounted) return;
        }
        if (nextStep.targetKey.currentContext != null) {
          setState(() {
            _index = candidate;
            _switching = false;
          });
          return;
        }
        candidate++;
      }
    } finally {
      if (mounted && _switching) {
        setState(() => _switching = false);
      }
    }

    await _close(persistIfChecked: true);
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final step = widget.steps[_index];
    final targetRect = _measureTarget(step, screenSize);
    final startRect = _lastRect ?? targetRect;
    _lastRect = targetRect;

    final isLast = _index == widget.steps.length - 1;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final safeTop = MediaQuery.paddingOf(context).top;
    final spaceBelow = screenSize.height - safeBottom - targetRect.bottom - 24;
    final spaceAbove = targetRect.top - safeTop - 24;
    final useCenterSheet = spaceBelow < 210 && spaceAbove < 210;
    final showBelow = !useCenterSheet && spaceBelow >= spaceAbove;
    final double maxCardHeight = useCenterSheet
        ? (screenSize.height - safeTop - safeBottom - 36).clamp(220.0, 460.0)
        : (showBelow ? spaceBelow : spaceAbove).clamp(210.0, 460.0);

    return FadeTransition(
      opacity: CurvedAnimation(parent: _fadeCtrl, curve: AppMotion.easeOut),
      child: Material(
        color: Colors.transparent,
        child: Stack(
          fit: StackFit.expand,
          children: [
            TweenAnimationBuilder<Rect?>(
              tween: RectTween(begin: startRect, end: targetRect),
              duration: AppMotion.popupDuration,
              curve: AppMotion.easeOut,
              builder: (_, animatedRect, _) {
                final rect = animatedRect ?? targetRect;
                return CustomPaint(
                  painter: _SpotlightCutoutPainter(
                    hole: rect,
                    radius: step.borderRadius,
                  ),
                  child: const SizedBox.expand(),
                );
              },
            ),
            // Area gelap menyerap sentuhan agar tidak sengaja tertutup.
            const Positioned.fill(
              child: AbsorbPointer(absorbing: true, child: SizedBox.expand()),
            ),
            Positioned(
              left: 18,
              right: 18,
              top: useCenterSheet
                  ? null
                  : (showBelow ? (targetRect.bottom + 12) : null),
              bottom: useCenterSheet
                  ? safeBottom + 16
                  : (showBelow
                        ? null
                        : (screenSize.height - targetRect.top + 12)),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxCardHeight),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: AppMotion.easeOut,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.04),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: Container(
                    key: ValueKey('spotlight_card_$_index'),
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x330F172A),
                          blurRadius: 24,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                step.icon,
                                size: 18,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${_index + 1} dari ${widget.steps.length}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            SpringPressButton(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => _close(persistIfChecked: true),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                child: Text(
                                  'Lewati',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Flexible(
                          child: SingleChildScrollView(
                            physics: const ClampingScrollPhysics(),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  step.title,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  step.description,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    height: 1.45,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () =>
                              setState(() => _dontShowAgain = !_dontShowAgain),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: Checkbox(
                                    value: _dontShowAgain,
                                    activeColor: AppColors.primary,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    onChanged: (v) => setState(
                                      () => _dontShowAgain = v ?? false,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'Jangan tampilkan panduan ini lagi',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: SpringPressButton(
                            borderRadius: BorderRadius.circular(12),
                            onTap: _next,
                            child: Container(
                              height: 42,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                isLast ? 'Selesai' : 'Lanjut',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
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
          ],
        ),
      ),
    );
  }
}

class _SpotlightCutoutPainter extends CustomPainter {
  final Rect hole;
  final double radius;

  const _SpotlightCutoutPainter({required this.hole, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final overlayPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final holeRRect = RRect.fromRectAndRadius(hole, Radius.circular(radius));
    final holePath = Path()..addRRect(holeRRect);
    final combined = Path.combine(
      PathOperation.difference,
      overlayPath,
      holePath,
    );

    canvas.drawPath(
      combined,
      Paint()..color = const Color(0xB80F172A),
    );
    canvas.drawRRect(
      holeRRect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightCutoutPainter oldDelegate) {
    return oldDelegate.hole != hole || oldDelegate.radius != radius;
  }
}
