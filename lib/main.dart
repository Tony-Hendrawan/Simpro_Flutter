import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/access_control.dart';
import 'core/di/app_services.dart';
import 'core/ui/app_components.dart';
import 'core/ui/app_motion.dart';
import 'features/authentication/presentation/pages/authentication_page.dart';
import 'features/authentication/presentation/pages/startup_welcome_page.dart';
import 'features/clients/presentation/pages/clients_page.dart';
import 'features/dashboard/presentation/pages/dashboard_page.dart';
import 'features/documents/presentation/pages/documents_page.dart';
import 'features/equipments/presentation/pages/equipments_page.dart';
import 'features/finance/presentation/pages/finance_page.dart';
import 'features/invoices/presentation/pages/invoices_page.dart';
import 'features/material_requests/presentation/pages/material_requests_page.dart';
import 'features/materials/presentation/pages/materials_page.dart';
import 'features/materials/presentation/pages/project_materials_page.dart';
import 'features/profile/presentation/pages/profile_page.dart';
import 'features/progress/presentation/pages/progress_history_page.dart';
import 'features/progress/presentation/pages/progress_report_page.dart';
import 'features/projects/presentation/pages/projects_page.dart';
import 'features/reports/presentation/pages/reports_export_page.dart';
import 'features/settings/presentation/pages/database_backup_page.dart';
import 'features/settings/presentation/pages/system_settings_page.dart';
import 'features/surveys/presentation/pages/survey_approvals_page.dart';
import 'features/surveys/presentation/pages/survey_submission_page.dart';
import 'features/surveys/presentation/pages/surveys_page.dart';
import 'features/users/presentation/pages/users_management_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  var hasSession = false;
  try {
    final services = await AppServices.init();
    hasSession = services.currentUser != null;
  } catch (e, st) {
    debugPrint('Inisialisasi layanan gagal: $e\n$st');
  }

  runApp(
    SimproApp(
      initialRoute: hasSession
          ? StartupWelcomePage.routeName
          : AuthenticationPage.routeName,
    ),
  );
}

class SimproApp extends StatelessWidget {
  final String initialRoute;

  const SimproApp({
    super.key,
    this.initialRoute = AuthenticationPage.routeName,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SIMPRO',
      debugShowCheckedModeBanner: false,
      navigatorKey: AppServices.isInitialized
          ? AppServices.instance.navigatorKey
          : null,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          brightness: Brightness.light,
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          surface: AppColors.surface,
          onSurface: AppColors.ink,
          error: AppColors.danger,
        ),
        scaffoldBackgroundColor: AppColors.background,
        canvasColor: AppColors.background,
        cardColor: AppColors.surface,
        dividerColor: AppColors.border,
        fontFamily: 'PlusJakartaSans',
        textTheme: ThemeData.light().textTheme.apply(
          fontFamily: 'PlusJakartaSans',
          bodyColor: AppColors.ink,
          displayColor: AppColors.ink,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        dialogTheme: const DialogThemeData(
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size(48, 48),
            elevation: 0,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.ink,
            minimumSize: const Size(48, 48),
            side: const BorderSide(color: AppColors.border, width: 1),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: AppColors.border,
          thickness: 1,
          space: 1,
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: AppPageTransitionsBuilder(),
            TargetPlatform.iOS: AppPageTransitionsBuilder(),
            TargetPlatform.linux: AppPageTransitionsBuilder(),
            TargetPlatform.macOS: AppPageTransitionsBuilder(),
            TargetPlatform.windows: AppPageTransitionsBuilder(),
          },
        ),
      ),
      initialRoute: initialRoute,
      onGenerateRoute: _onGenerateRoute,
    );
  }

  static Route<dynamic> _onGenerateRoute(RouteSettings settings) {
    final routes = <String, WidgetBuilder>{
      '/': (_) => const AuthenticationPage(),
      StartupWelcomePage.routeName: (_) => const StartupWelcomePage(),
      AuthenticationPage.routeName: (_) => const AuthenticationPage(),
      '/login': (_) => const AuthenticationPage(),
      DashboardPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.dashboardView,
            child: DashboardPage(),
          ),
      ProfilePage.routeName: (_) => const PermissionGuard(
            child: ProfilePage(),
          ),
      SystemSettingsPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.settingsView,
            settingsAccess: true,
            child: SystemSettingsPage(),
          ),
      DatabaseBackupPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.settingsBackupDatabase,
            child: DatabaseBackupPage(),
          ),
      ClientsPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.clientsView,
            child: ClientsPage(),
          ),
      SurveysPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.siteSurveysView,
            child: SurveysPage(),
          ),
      SurveySubmissionPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.siteSurveysCreate,
            child: SurveySubmissionPage(),
          ),
      SurveyApprovalsPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.siteSurveysApprove,
            child: SurveyApprovalsPage(),
          ),
      ProjectsPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.projectsView,
            child: ProjectsPage(),
          ),
      ProgressReportPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.progressView,
            child: ProgressReportPage(),
          ),
      ProgressHistoryPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.progressView,
            child: ProgressHistoryPage(),
          ),
      MaterialsPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.materialsView,
            child: MaterialsPage(),
          ),
      MaterialsPage.projectItemsRouteName: (_) => const PermissionGuard(
            permission: AppPermissions.materialsView,
            child: ProjectMaterialsPage(),
          ),
      MaterialRequestsPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.materialRequestsView,
            child: MaterialRequestsPage(),
          ),
      MaterialRequestsPage.approvalsRouteName: (_) => const PermissionGuard(
            permission: AppPermissions.materialRequestsView,
            ownerOnly: true,
            child: MaterialRequestsPage(approvalsMode: true),
          ),
      EquipmentsPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.equipmentsView,
            child: EquipmentsPage(),
          ),
      FinancePage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.financeView,
            child: FinancePage(),
          ),
      InvoicesPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.financeView,
            child: InvoicesPage(),
          ),
      DocumentsPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.documentsView,
            child: DocumentsPage(),
          ),
      ReportsExportPage.routeName: (_) => const PermissionGuard(
            permission: AppPermissions.reportsView,
            child: ReportsExportPage(),
          ),
      UsersManagementPage.routeName: (_) => PermissionGuard(
            permission: AppPermissions.usersView,
            child: UsersManagementPage(),
          ),
    };

    final builder =
        routes[settings.name] ?? routes[AuthenticationPage.routeName]!;

    final isAuthRoute = settings.name == '/' ||
        settings.name == StartupWelcomePage.routeName ||
        settings.name == AuthenticationPage.routeName ||
        settings.name == '/login' ||
        !routes.containsKey(settings.name);
    if (isAuthRoute) {
      return PageRouteBuilder<dynamic>(
        settings: settings,
        transitionDuration: const Duration(milliseconds: 280),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (context, animation, secondaryAnimation) =>
            builder(context),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          ),
          child: child,
        ),
      );
    }

    return buildSlideRoute<dynamic>(builder, settings: settings);
  }

  /// Transisi berpasangan Slide-In & Slide-Out halus untuk seluruh perpindahan halaman.
  static PageRouteBuilder<T> buildSlideRoute<T>(
    WidgetBuilder builder, {
    RouteSettings? settings,
  }) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 340),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) => builder(context),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final inCurve = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        final outCurve = CurvedAnimation(
          parent: secondaryAnimation,
          curve: Curves.easeInOutCubic,
          reverseCurve: Curves.easeInOutCubic,
        );

        final slideIn = Tween<Offset>(
          begin: const Offset(0.28, 0),
          end: Offset.zero,
        ).animate(inCurve);
        final fadeIn = CurvedAnimation(
          parent: animation,
          curve: const Interval(0.0, 0.72, curve: Curves.easeOut),
        );

        final slideOut = Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(-0.18, 0),
        ).animate(outCurve);
        final fadeOut = Tween<double>(
          begin: 1.0,
          end: 0.90,
        ).animate(outCurve);

        return SlideTransition(
          position: slideOut,
          child: FadeTransition(
            opacity: fadeOut,
            child: FadeTransition(
              opacity: fadeIn,
              child: SlideTransition(
                position: slideIn,
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}
