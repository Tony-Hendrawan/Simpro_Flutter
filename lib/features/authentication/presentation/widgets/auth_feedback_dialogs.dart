import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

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
    int? remainingAttempts,
    Duration? lockDuration,
  }) {
    return _showModal<bool>(
      context: context,
      barrierDismissible: true,
      child: _AuthFailurePopup(
        error: error,
        remainingAttempts: remainingAttempts,
        lockDuration: lockDuration,
      ),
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
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (dialogCtx, _, _) {
        return SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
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
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        final scale = Tween<double>(begin: 0.90, end: 1.0).animate(curved);
        return FadeTransition(
          opacity: curved,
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
  Timer? _countdownTimer;
  int _secondsLeft = 3;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _checkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        _closePopup();
      } else {
        setState(() => _secondsLeft -= 1);
      }
    });
  }

  void _closePopup() {
    if (_closed || !mounted) return;
    _closed = true;
    _countdownTimer?.cancel();
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _checkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFD1FAE5)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1E059669),
            blurRadius: 24,
            offset: Offset(0, 10),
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
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.successSoft,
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
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Mohon tunggu selama $_secondsLeft detik...',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: AppColors.muted,
            ),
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
  final int? remainingAttempts;
  final Duration? lockDuration;

  const _AuthFailurePopup({
    required this.error,
    this.remainingAttempts,
    this.lockDuration,
  });

  @override
  State<_AuthFailurePopup> createState() => _AuthFailurePopupState();
}

class _AuthFailurePopupState extends State<_AuthFailurePopup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _iconCtrl;
  Timer? _lockTimer;
  Duration _remainingLock = Duration.zero;

  @override
  void initState() {
    super.initState();
    _iconCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..forward();

    if (widget.lockDuration != null && widget.lockDuration! > Duration.zero) {
      _remainingLock = widget.lockDuration!;
      _lockTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        if (_remainingLock.inSeconds <= 1) {
          t.cancel();
          setState(() => _remainingLock = Duration.zero);
        } else {
          setState(() => _remainingLock -= const Duration(seconds: 1));
        }
      });
    }
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    _iconCtrl.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final totalSecs = d.inSeconds.clamp(0, 86400);
    final mins = (totalSecs ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSecs % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final isLocked = _remainingLock > Duration.zero;
    final titleText = isLocked
        ? 'Percobaan Login Terlalu Banyak'
        : widget.error.title;
    final messageText = isLocked
        ? 'Login ditunda sementara. Silakan coba lagi dalam ${_formatDuration(_remainingLock)}.'
        : (widget.remainingAttempts != null
            ? 'Username atau kata sandi tidak sesuai. Sisa percobaan: ${widget.remainingAttempts}.'
            : widget.error.message);

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: AppColors.danger.withValues(alpha: 0.14),
            blurRadius: 24,
            offset: const Offset(0, 10),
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
              final wobble = math.sin(t * math.pi * 3) * (1 - t) * 5.0;
              return Transform.translate(
                offset: Offset(wobble, 0),
                child: child,
              );
            },
            child: Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.dangerSoft,
              ),
              child: const Icon(
                Icons.close_rounded,
                size: 38,
                color: AppColors.danger,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            titleText,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            messageText,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: AppColors.muted,
              height: 1.4,
            ),
          ),
          if (!isLocked && widget.remainingAttempts == null) ...[
            const SizedBox(height: 6),
            Text(
              widget.error.hint,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.muted,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).pop(false),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Coba Lagi',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
