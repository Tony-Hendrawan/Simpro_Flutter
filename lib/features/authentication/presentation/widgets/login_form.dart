import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../data/login_throttle_service.dart';
import '../../domain/entities/auth_error.dart';
import '../blocs/auth_bloc.dart';
import '../blocs/auth_event.dart';
import '../blocs/auth_state.dart';
import 'auth_feedback_dialogs.dart';

class LoginForm extends StatefulWidget {
  const LoginForm({super.key});

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();
  late final AnimationController _shakeCtrl;

  bool _showPassword = false;
  bool _isPressed = false;
  Timer? _lockCountdownTimer;
  Duration _lockRemaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _usernameFocus.addListener(_handleFocusChange);
    _passwordFocus.addListener(_handleFocusChange);
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _refreshThrottleStatus();
  }

  Future<void> _refreshThrottleStatus() async {
    final status = await LoginThrottleService.getStatus();
    if (!mounted) return;
    _lockCountdownTimer?.cancel();
    if (status.isLocked) {
      setState(() => _lockRemaining = status.remainingLockDuration);
      _lockCountdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        if (_lockRemaining.inSeconds <= 1) {
          t.cancel();
          setState(() => _lockRemaining = Duration.zero);
        } else {
          setState(() => _lockRemaining -= const Duration(seconds: 1));
        }
      });
    } else if (_lockRemaining != Duration.zero) {
      setState(() => _lockRemaining = Duration.zero);
    }
  }

  void _handleFocusChange() {
    if (mounted) setState(() {});
  }

  void _triggerShake() {
    if (mounted) _shakeCtrl.forward(from: 0);
  }

  @override
  void dispose() {
    _lockCountdownTimer?.cancel();
    _usernameFocus.removeListener(_handleFocusChange);
    _passwordFocus.removeListener(_handleFocusChange);
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _shakeCtrl.dispose();
    super.dispose();
  }

  Future<void> _onSubmit() async {
    FocusScope.of(context).unfocus();
    final throttle = await LoginThrottleService.getStatus();
    if (!mounted) return;
    if (throttle.isLocked) {
      await _refreshThrottleStatus();
      if (!mounted) return;
      _triggerShake();
      await AuthFeedbackDialogs.showFailure(
        context,
        error: AuthError.validation(
          'Terlalu banyak percobaan login. Silakan tunggu.',
        ),
        lockDuration: throttle.remainingLockDuration,
      );
      return;
    }

    if (!_formKey.currentState!.validate()) {
      _triggerShake();
      final userEmpty = _usernameController.text.trim().isEmpty;
      final passEmpty = _passwordController.text.isEmpty;
      final msg = userEmpty && passEmpty
          ? 'Username dan kata sandi wajib diisi sebelum masuk.'
          : (userEmpty
              ? 'Username tidak boleh kosong.'
              : 'Kata sandi tidak boleh kosong.');
      await AuthFeedbackDialogs.showFailure(
        context,
        error: AuthError.validation(msg),
      );
      return;
    }

    context.read<AuthBloc>().add(
      AuthLoginRequested(
        username: _usernameController.text.trim(),
        password: _passwordController.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is AuthFailure) {
          _triggerShake();
          _refreshThrottleStatus();
        } else if (state is AuthSuccess) {
          _lockCountdownTimer?.cancel();
          if (_lockRemaining != Duration.zero) {
            setState(() => _lockRemaining = Duration.zero);
          }
        }
      },
      child: AnimatedBuilder(
        animation: _shakeCtrl,
        builder: (context, child) {
          final t = _shakeCtrl.value;
          final dx = t > 0 && t < 1
              ? math.sin(t * math.pi * 6) * (1 - t) * 10
              : 0.0;
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.border),
            boxShadow: const [
              BoxShadow(
                color: Color(0x140F172A),
                blurRadius: 28,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ModernAuthField(
                  label: 'USERNAME',
                  hint: 'Contoh: admin, owner, logistik',
                  controller: _usernameController,
                  focusNode: _usernameFocus,
                  icon: Icons.person_rounded,
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Username tidak boleh kosong';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 18),
                _ModernAuthField(
                  label: 'KATA SANDI',
                  hint: '••••••••',
                  controller: _passwordController,
                  focusNode: _passwordFocus,
                  icon: _showPassword
                      ? Icons.lock_open_rounded
                      : Icons.lock_rounded,
                  obscureText: !_showPassword,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _onSubmit(),
                  trailing: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Material(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () =>
                            setState(() => _showPassword = !_showPassword),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: Icon(
                              _showPassword
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              key: ValueKey(_showPassword),
                              size: 18,
                              color: _passwordFocus.hasFocus
                                  ? AppColors.primary
                                  : AppColors.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Kata sandi tidak boleh kosong';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 24),
                BlocBuilder<AuthBloc, AuthState>(
                  builder: (context, state) {
                    final isLoading = state is AuthLoading;
                    return GestureDetector(
                      onTapDown: isLoading
                          ? null
                          : (_) => setState(() => _isPressed = true),
                      onTapUp: (_) => setState(() => _isPressed = false),
                      onTapCancel: () => setState(() => _isPressed = false),
                      child: AnimatedScale(
                        scale: _isPressed ? 0.98 : 1.0,
                        duration: const Duration(milliseconds: 110),
                        curve: Curves.easeOut,
                        child: SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(15),
                              gradient: isLoading
                                  ? null
                                  : const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0xFF2563EB),
                                        Color(0xFF1D4ED8),
                                        Color(0xFF1E40AF),
                                      ],
                                    ),
                              color: isLoading ? const Color(0xFF93C5FD) : null,
                              boxShadow: isLoading
                                  ? null
                                  : const [
                                      BoxShadow(
                                        color: Color(0x451D4ED8),
                                        blurRadius: 18,
                                        offset: Offset(0, 8),
                                      ),
                                    ],
                            ),
                            child: SpringPressButton(
                              enabled: !isLoading,
                              borderRadius: BorderRadius.circular(15),
                              child: ElevatedButton(
                                onPressed: isLoading ? null : _onSubmit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  disabledBackgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                ),
                                child: isLoading
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2.5,
                                        ),
                                      )
                                    : Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            _lockRemaining > Duration.zero
                                                ? 'TUNGGU ${(_lockRemaining.inSeconds ~/ 60).toString().padLeft(2, '0')}:${(_lockRemaining.inSeconds % 60).toString().padLeft(2, '0')}'
                                                : 'MASUK',
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1.5,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Icon(
                                            _lockRemaining > Duration.zero
                                                ? Icons.lock_clock_rounded
                                                : Icons.arrow_forward_rounded,
                                            size: 19,
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Komponen input modern dengan badge ikon reaktif dan efek glow saat fokus (halus di Android 9+).
class _ModernAuthField extends StatelessWidget {
  final String label;
  final String hint;
  final TextEditingController controller;
  final FocusNode focusNode;
  final IconData icon;
  final bool obscureText;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String> validator;
  final Widget? trailing;

  const _ModernAuthField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.focusNode,
    required this.icon,
    required this.textInputAction,
    required this.validator,
    this.obscureText = false,
    this.onSubmitted,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final focused = focusNode.hasFocus;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: focused ? AppColors.primary : const Color(0xFF475569),
              letterSpacing: 0.9,
            ),
            child: Text(label),
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: focused ? Colors.white : AppColors.background,
            borderRadius: BorderRadius.circular(15),
            boxShadow: focused
                ? const [
                    BoxShadow(
                      color: Color(0x1E1D4ED8),
                      blurRadius: 14,
                      offset: Offset(0, 5),
                    ),
                  ]
                : const [],
          ),
          child: TextFormField(
            controller: controller,
            focusNode: focusNode,
            obscureText: obscureText,
            textInputAction: textInputAction,
            autocorrect: false,
            onFieldSubmitted: onSubmitted,
            validator: validator,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(
                color: AppColors.subtle,
                fontWeight: FontWeight.w400,
                fontSize: 13.5,
              ),
              prefixIcon: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: focused
                        ? AppColors.primary
                        : AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      icon,
                      key: ValueKey('${icon.codePoint}_$focused'),
                      size: 19,
                      color: focused ? Colors.white : AppColors.primary,
                    ),
                  ),
                ),
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 58,
                minHeight: 48,
              ),
              suffixIcon: trailing,
              filled: true,
              fillColor: Colors.transparent,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 16,
                horizontal: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(
                  color: AppColors.border,
                  width: 1.2,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.8,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(
                  color: AppColors.danger,
                  width: 1.4,
                ),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(
                  color: AppColors.danger,
                  width: 1.8,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
