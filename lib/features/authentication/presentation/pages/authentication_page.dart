import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart' show Either, Left;

import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/ui/app_components.dart';
import '../../../../core/ui/app_motion.dart';
import '../../data/login_throttle_service.dart';
import '../../domain/entities/auth_error.dart';
import '../../domain/entities/authentication.dart';
import '../../domain/repositories/authentication_repository.dart';
import '../../domain/use_cases/login_use_case.dart';
import '../../../dashboard/presentation/pages/dashboard_page.dart';
import '../blocs/auth_bloc.dart';
import '../blocs/auth_state.dart';
import '../widgets/auth_feedback_dialogs.dart';
import '../widgets/login_form.dart';

class AuthenticationPage extends StatefulWidget {
  const AuthenticationPage({super.key});

  static const String routeName = '/authentication';

  @override
  State<AuthenticationPage> createState() => _AuthenticationPageState();
}

class _AuthenticationPageState extends State<AuthenticationPage> {
  late final AuthBloc _bloc;

  @override
  void initState() {
    super.initState();
    if (AppServices.isInitialized) {
      final services = AppServices.instance;
      _bloc = AuthBloc(loginUseCase: services.loginUseCase);
    } else {
      final dummyRepo = _UnconfiguredAuthRepository();
      _bloc = AuthBloc(loginUseCase: LoginUseCase(dummyRepo));
    }
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _bloc,
      child: const _AuthenticationView(),
    );
  }
}

class _AuthenticationView extends StatefulWidget {
  const _AuthenticationView();

  @override
  State<_AuthenticationView> createState() => _AuthenticationViewState();
}

class _AuthenticationViewState extends State<_AuthenticationView>
    with TickerProviderStateMixin {
  bool _showWelcome = true;
  bool _feedbackVisible = false;
  Timer? _welcomeTimer;

  late final AnimationController _welcomeCtrl;
  late final Animation<double> _welcomeFade;
  late final Animation<double> _welcomeScale;
  late final Animation<Offset> _welcomeSlide;
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _welcomeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _welcomeFade = CurvedAnimation(
      parent: _welcomeCtrl,
      curve: Curves.easeOutCubic,
    );
    _welcomeScale = Tween<double>(begin: 0.86, end: 1.0).animate(
      CurvedAnimation(parent: _welcomeCtrl, curve: Curves.easeOutBack),
    );
    _welcomeSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _welcomeCtrl, curve: Curves.easeOutCubic),
    );

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _welcomeCtrl.forward();
    _welcomeTimer = Timer(
      const Duration(milliseconds: 1900),
      _proceedToLogin,
    );
  }

  void _proceedToLogin() {
    if (!mounted || !_showWelcome) return;
    _welcomeTimer?.cancel();
    _pulseCtrl.stop();
    setState(() => _showWelcome = false);
  }

  Future<void> _handleAuthState(BuildContext context, AuthState state) async {
    if (_feedbackVisible) return;

    if (state is AuthFailure) {
      _feedbackVisible = true;
      final isCredentialFailure =
          state.error.kind == AuthErrorKind.invalidCredentials;
      final status = isCredentialFailure
          ? await LoginThrottleService.recordFailure()
          : await LoginThrottleService.getStatus();
      if (!context.mounted) {
        _feedbackVisible = false;
        return;
      }
      await AuthFeedbackDialogs.showFailure(
        context,
        error: state.error,
        remainingAttempts: isCredentialFailure && !status.isLocked
            ? status.remainingAttempts
            : null,
        lockDuration: status.isLocked ? status.remainingLockDuration : null,
      );
      _feedbackVisible = false;
      return;
    }

    if (state is AuthSuccess) {
      _feedbackVisible = true;
      await LoginThrottleService.resetOnSuccess();
      if (!context.mounted) {
        _feedbackVisible = false;
        return;
      }
      await AuthFeedbackDialogs.showSuccess(context, user: state.user);
      _feedbackVisible = false;
      if (context.mounted) {
        Navigator.pushReplacementNamed(context, DashboardPage.routeName);
      }
    }
  }

  @override
  void dispose() {
    _welcomeTimer?.cancel();
    _welcomeCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: _showWelcome ? const Color(0xFF0A1429) : AppColors.background,
        body: BlocListener<AuthBloc, AuthState>(
          listener: _handleAuthState,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: _ModernHeroBackdrop(fullScreen: _showWelcome),
              ),
              Positioned.fill(
                child: SafeArea(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 650),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    layoutBuilder: (currentChild, previousChildren) => Stack(
                      fit: StackFit.expand,
                      alignment: Alignment.center,
                      children: [
                        ...previousChildren,
                        ?currentChild,
                      ],
                    ),
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.04),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: _showWelcome
                        ? _WelcomeIntroStage(
                            key: const ValueKey('welcome_stage'),
                            fade: _welcomeFade,
                            scale: _welcomeScale,
                            slide: _welcomeSlide,
                            pulseCtrl: _pulseCtrl,
                            onSkip: _proceedToLogin,
                          )
                        : const _LoginStage(key: ValueKey('login_stage')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Layar sambutan awal (Welcome Page): Logo di tengah, SIMPRO, Sistem Informasi Manajemen Proyek, dan CV. Arthamas Graha.
class _WelcomeIntroStage extends StatelessWidget {
  final Animation<double> fade;
  final Animation<double> scale;
  final Animation<Offset> slide;
  final AnimationController pulseCtrl;
  final VoidCallback onSkip;

  const _WelcomeIntroStage({
    super.key,
    required this.fade,
    required this.scale,
    required this.slide,
    required this.pulseCtrl,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onSkip,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: constraints.maxWidth,
                minHeight: constraints.maxHeight,
              ),
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
              const Spacer(),
              FadeTransition(
                opacity: fade,
                child: SlideTransition(
                  position: slide,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ScaleTransition(
                        scale: scale,
                        child: AnimatedBuilder(
                          animation: pulseCtrl,
                          builder: (context, child) {
                            final glow = 0.22 + (pulseCtrl.value * 0.18);
                            return Container(
                              width: 112,
                              height: 112,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(30),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.75),
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF3B82F6)
                                        .withValues(alpha: glow),
                                    blurRadius: 34,
                                    spreadRadius: 3,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: child,
                            );
                          },
                          child: Image.asset(
                            'assets/images/icon.png',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stack) => const Icon(
                              Icons.apartment_rounded,
                              color: AppColors.primary,
                              size: 48,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Builder(
                        builder: (context) {
                          if (!AppServices.isInitialized) {
                            return const Text(
                              'SIMPRO',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 38,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 6,
                                height: 1.1,
                              ),
                            );
                          }
                          return ValueListenableBuilder<AppBranding>(
                            valueListenable:
                                AppServices.instance.brandingNotifier,
                            builder: (_, branding, _) => Text(
                              branding.appName.toUpperCase(),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 38,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 6,
                                height: 1.1,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Sistem Informasi Manajemen Proyek',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFE2E8F0),
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.3,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const _BrandAccentBar(),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: const Text(
                          'CV. Arthamas Graha',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              FadeTransition(
                opacity: fade,
                child: Column(
                  children: [
                    SizedBox(
                      width: 110,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          minHeight: 3,
                          backgroundColor: Colors.white.withValues(alpha: 0.16),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF60A5FA),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Ketuk layar untuk lanjut',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Layar Login utama setelah Welcome Intro.
class _LoginStage extends StatelessWidget {
  const _LoginStage({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
                  child: Column(
                    children: [
                      const StaggeredEntrance(
                        index: 0,
                        child: _CenteredBrandIdentity(),
                      ),
                      const SizedBox(height: 26),
                      const StaggeredEntrance(index: 1, child: LoginForm()),
                      const SizedBox(height: 24),
                      StaggeredEntrance(
                        index: 2,
                        child: Text(
                          '© ${DateTime.now().year} CV. Arthamas Graha · Manajemen Proyek',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.subtle,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Latar arsitektural bertema konstruksi dengan animasi morph yang halus di Android 9+.
class _ModernHeroBackdrop extends StatelessWidget {
  final bool fullScreen;

  const _ModernHeroBackdrop({required this.fullScreen});

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final targetHeight = fullScreen
        ? screenHeight
        : (screenHeight * 0.44).clamp(320.0, 410.0);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeInOutCubic,
      width: double.infinity,
      height: targetHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(fullScreen ? 0 : 36),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0A1429),
                  Color(0xFF132A5E),
                  Color(0xFF1D4ED8),
                ],
              ),
            ),
          ),
          Opacity(
            opacity: 0.88,
            child: Image.asset(
              'assets/images/login_backdrop.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (context, error, stack) => Image.asset(
                'assets/images/bg.jpg',
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF0A1429).withValues(alpha: 0.35),
                  const Color(0xFF0F172A).withValues(alpha: 0.68),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Logo atas-tengah, teks besar SIMPRO, dan subjudul CV. Arthamas Graha Login.
class _CenteredBrandIdentity extends StatelessWidget {
  const _CenteredBrandIdentity();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 88,
          height: 88,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(25),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.72),
              width: 2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x3D091020),
                blurRadius: 24,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Image.asset(
            'assets/images/icon.png',
            fit: BoxFit.contain,
            errorBuilder: (context, error, stack) => const Icon(
              Icons.apartment_rounded,
              color: AppColors.primary,
              size: 40,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Builder(
          builder: (context) {
            if (!AppServices.isInitialized) {
              return const Text(
                'SIMPRO',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 5,
                  height: 1.1,
                ),
              );
            }
            return ValueListenableBuilder<AppBranding>(
              valueListenable: AppServices.instance.brandingNotifier,
              builder: (_, branding, _) => Text(
                branding.appName.toUpperCase(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 5,
                  height: 1.1,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        const Text(
          'CV. Arthamas Graha Login',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFFE2E8F0),
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 10),
        const _BrandAccentBar(),
      ],
    );
  }
}

class _BrandAccentBar extends StatelessWidget {
  const _BrandAccentBar();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 28,
          height: 3.5,
          decoration: BoxDecoration(
            color: const Color(0xFF60A5FA),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Container(
          width: 14,
          height: 3.5,
          decoration: BoxDecoration(
            color: const Color(0xFFEF4444),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }
}

class _UnconfiguredAuthRepository implements AuthenticationRepository {
  @override
  Future<Authentication?> getCurrentUser() async => null;

  @override
  Future<Either<AuthError, Authentication>> loginWithUsernamePassword({
    required String username,
    required String password,
  }) async =>
      Left(
        AuthError.fromException(
          const ApiException('Layanan belum siap.', statusCode: 503),
        ),
      );

  @override
  Future<void> logout() async {}

  @override
  Future<Either<String, Authentication>> refreshProfile() async =>
      const Left('Layanan belum siap.');

  @override
  Future<Either<String, String>> updatePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async =>
      const Left('Layanan belum siap.');

  @override
  Future<Either<String, Authentication>> updateUsername(
    String username, {
    String? name,
  }) async =>
      const Left('Layanan belum siap.');

  @override
  Future<Either<String, Authentication>> updateProfile({
    required String name,
    String? email,
  }) async =>
      const Left('Layanan belum siap.');
}
