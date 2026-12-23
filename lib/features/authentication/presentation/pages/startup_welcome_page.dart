import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/di/app_services.dart';
import '../../../dashboard/presentation/pages/dashboard_page.dart';
import '../widgets/welcome_intro_stage.dart';
import 'authentication_page.dart';

/// Halaman Welcome Screen saat aplikasi dibuka dalam kondisi sudah login.
class StartupWelcomePage extends StatefulWidget {
  static const routeName = '/welcome';

  const StartupWelcomePage({super.key});

  @override
  State<StartupWelcomePage> createState() => _StartupWelcomePageState();
}

class _StartupWelcomePageState extends State<StartupWelcomePage> {
  Timer? _timer;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1450), _proceedNext);
  }

  void _proceedNext() {
    if (!mounted || _navigated) return;
    _navigated = true;
    _timer?.cancel();
    final hasSession =
        AppServices.isInitialized && AppServices.instance.currentUser != null;
    Navigator.pushReplacementNamed(
      context,
      hasSession ? DashboardPage.routeName : AuthenticationPage.routeName,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFF0A1429),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF0A1429),
        body: DecoratedBox(
          decoration: const BoxDecoration(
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
          child: SafeArea(
            child: WelcomeIntroStage(
              key: const ValueKey('startup_welcome_stage'),
              onSkip: _proceedNext,
            ),
          ),
        ),
      ),
    );
  }
}
