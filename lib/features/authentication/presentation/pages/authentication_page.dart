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
import '../widgets/welcome_intro_stage.dart';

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

class _AuthenticationViewState extends State<_AuthenticationView> {
  bool _showWelcome = true;
  bool _feedbackVisible = false;
  Timer? _welcomeTimer;

  @override
  void initState() {
    super.initState();
    _welcomeTimer = Timer(
      const Duration(milliseconds: 1650),
      _proceedToLogin,
    );
  }

  void _proceedToLogin() {
    if (!mounted || !_showWelcome) return;
    _welcomeTimer?.cancel();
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
                    duration: AppMotion.resolveDuration(
                      context,
                      const Duration(milliseconds: 360),
                    ),
                    switchInCurve: AppMotion.easeOut,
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
                            begin: const Offset(0, 0.03),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: _showWelcome
                        ? WelcomeIntroStage(
                            key: const ValueKey('welcome_stage'),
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

/// Latar arsitektural bertema konstruksi dengan GPU-composited opacity transition (60fps).
class _ModernHeroBackdrop extends StatelessWidget {
  final bool fullScreen;

  const _ModernHeroBackdrop({required this.fullScreen});

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final headerHeight = (screenHeight * 0.44).clamp(320.0, 410.0);

    return SizedBox(
      width: double.infinity,
      height: screenHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(
            alignment: Alignment.topCenter,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(36),
              ),
              child: SizedBox(
                width: double.infinity,
                height: headerHeight,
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
                            Color(0xFF000080),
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
              ),
            ),
          ),
          IgnorePointer(
            child: AnimatedOpacity(
              opacity: fullScreen ? 1.0 : 0.0,
              duration: AppMotion.resolveDuration(
                context,
                const Duration(milliseconds: 360),
              ),
              curve: AppMotion.easeOut,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF0A1429),
                      Color(0xFF000080),
                      Color(0xFF132A5E),
                    ],
                  ),
                ),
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
        const BrandAccentBar(),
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
