import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/di/app_services.dart';
import '../../../../core/ui/app_components.dart';
import '../../domain/entities/auth_error.dart';
import '../../domain/entities/authentication.dart';

/// Helper pop-up animasi modern untuk feedback Login Berhasil dan Login Gagal.
class AuthFeedbackDialogs {
  AuthFeedbackDialogs._();

  static Future<void> showSuccess(
    BuildContext context, {
    required Authentication user,
  }) {
    return _showModal<void>(
      context: context,
      barrierDismissible: false,
      child: _AuthSuccessPopup(user: user),
    );
  }

  static Future<bool?> showFailure(
    BuildContext context, {
    required AuthError error,
  }) {
    return _showModal<bool>(
      context: context,
      barrierDismissible: true,
      child: _AuthFailurePopup(error: error),
    );
  }

  static Future<T?> _showModal<T>({
    required BuildContext context,
    required bool barrierDismissible,
    required Widget child,
  }) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: 'AuthFeedback',
      barrierColor: const Color(0x88091020),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (dialogCtx, _, _) {
        return SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Material(
                  color: Colors.transparent,
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, animation, _, dialogChild) {
        final scale = Tween<double>(begin: 0.86, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
        );
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: scale, child: dialogChild),
        );
      },
    );
  }
}

class _AuthSuccessPopup extends StatefulWidget {
  final Authentication user;

  const _AuthSuccessPopup({required this.user});

  @override
  State<_AuthSuccessPopup> createState() => _AuthSuccessPopupState();
}

class _AuthSuccessPopupState extends State<_AuthSuccessPopup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _checkCtrl;
  Timer? _autoCloseTimer;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _checkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    )..forward();

    _autoCloseTimer = Timer(
      const Duration(milliseconds: 1450),
      _closePopup,
    );
  }

  void _closePopup() {
    if (_closed || !mounted) return;
    _closed = true;
    _autoCloseTimer?.cancel();
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _autoCloseTimer?.cancel();
    _checkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFD1FAE5)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x28059669),
            blurRadius: 32,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _checkCtrl,
            builder: (context, _) {
              final t = CurvedAnimation(
                parent: _checkCtrl,
                curve: Curves.easeOutCubic,
              ).value;
              return Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.successSoft,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.success.withValues(alpha: 0.20 * t),
                      blurRadius: 18 * t,
                      spreadRadius: 4 * t,
                    ),
                  ],
                ),
                child: CustomPaint(
                  painter: _AnimatedCheckmarkPainter(progress: t),
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          const Text(
            'Login Berhasil',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Selamat datang kembali, ${widget.user.name}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              widget.user.displayRole,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton(
              onPressed: _closePopup,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Masuk ke Dashboard',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Mengalihkan otomatis...',
            style: TextStyle(fontSize: 11, color: AppColors.subtle),
          ),
        ],
      ),
    );
  }
}

class _AnimatedCheckmarkPainter extends CustomPainter {
  final double progress;

  const _AnimatedCheckmarkPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringPaint = Paint()
      ..color = AppColors.success
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    final ringProgress = (progress * 1.4).clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: size.width * 0.34),
      -math.pi / 2,
      math.pi * 2 * ringProgress,
      false,
      ringPaint,
    );

    final checkProgress = ((progress - 0.32) / 0.68).clamp(0.0, 1.0);
    if (checkProgress > 0) {
      final p1 = Offset(size.width * 0.33, size.height * 0.51);
      final p2 = Offset(size.width * 0.45, size.height * 0.63);
      final p3 = Offset(size.width * 0.68, size.height * 0.39);

      final path = Path()..moveTo(p1.dx, p1.dy);
      if (checkProgress <= 0.45) {
        final t = checkProgress / 0.45;
        path.lineTo(
          p1.dx + (p2.dx - p1.dx) * t,
          p1.dy + (p2.dy - p1.dy) * t,
        );
      } else {
        path.lineTo(p2.dx, p2.dy);
        final t = (checkProgress - 0.45) / 0.55;
        path.lineTo(
          p2.dx + (p3.dx - p2.dx) * t,
          p2.dy + (p3.dy - p2.dy) * t,
        );
      }

      final checkPaint = Paint()
        ..color = AppColors.success
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, checkPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AnimatedCheckmarkPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _AuthFailurePopup extends StatefulWidget {
  final AuthError error;

  const _AuthFailurePopup({required this.error});

  @override
  State<_AuthFailurePopup> createState() => _AuthFailurePopupState();
}

class _AuthFailurePopupState extends State<_AuthFailurePopup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _iconCtrl;

  @override
  void initState() {
    super.initState();
    _iconCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..forward();
  }

  @override
  void dispose() {
    _iconCtrl.dispose();
    super.dispose();
  }

  ({IconData icon, Color fg, Color bg}) _visualStyle() {
    return switch (widget.error.kind) {
      AuthErrorKind.invalidCredentials => (
          icon: Icons.lock_person_rounded,
          fg: AppColors.danger,
          bg: AppColors.dangerSoft,
        ),
      AuthErrorKind.validation => (
          icon: Icons.warning_amber_rounded,
          fg: AppColors.warning,
          bg: AppColors.warningSoft,
        ),
      AuthErrorKind.forbidden => (
          icon: Icons.block_rounded,
          fg: AppColors.danger,
          bg: AppColors.dangerSoft,
        ),
      AuthErrorKind.rateLimited => (
          icon: Icons.hourglass_top_rounded,
          fg: AppColors.warning,
          bg: AppColors.warningSoft,
        ),
      AuthErrorKind.networkTimeout => (
          icon: Icons.timer_off_outlined,
          fg: AppColors.warning,
          bg: AppColors.warningSoft,
        ),
      AuthErrorKind.networkOffline => (
          icon: Icons.wifi_off_rounded,
          fg: AppColors.warning,
          bg: AppColors.warningSoft,
        ),
      AuthErrorKind.endpointNotFound || AuthErrorKind.invalidResponse => (
          icon: Icons.dns_rounded,
          fg: AppColors.danger,
          bg: AppColors.dangerSoft,
        ),
      AuthErrorKind.serverError || AuthErrorKind.unknown => (
          icon: Icons.cloud_off_rounded,
          fg: AppColors.danger,
          bg: AppColors.dangerSoft,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final style = _visualStyle();
    final canOpenServer =
        widget.error.canAdjustServer && AppServices.isInitialized;

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: style.fg.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: style.fg.withValues(alpha: 0.16),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _iconCtrl,
            builder: (context, child) {
              final t = _iconCtrl.value;
              final wobble = math.sin(t * math.pi * 4) * (1 - t) * 7.0;
              return Transform.translate(
                offset: Offset(wobble, 0),
                child: child,
              );
            },
            child: Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: style.bg,
              ),
              child: Icon(style.icon, size: 34, color: style.fg),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: style.bg,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              widget.error.badgeLabel,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: style.fg,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            widget.error.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.error.message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.muted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 15,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.error.hint,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.muted,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              if (canOpenServer) ...[
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.ink,
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Atur Server',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: style.fg,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Coba Lagi',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
