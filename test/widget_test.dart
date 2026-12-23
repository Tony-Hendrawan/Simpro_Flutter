import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simpro/core/access_control.dart';
import 'package:simpro/core/config/app_config.dart';
import 'package:simpro/core/db/app_database.dart';
import 'package:simpro/core/di/app_services.dart';
import 'package:simpro/core/network/api_exception.dart';
import 'package:simpro/core/network/connectivity_service.dart';
import 'package:simpro/core/storage/token_store.dart';
import 'package:simpro/core/ui/app_components.dart';
import 'package:simpro/core/ui/modern_form_widgets.dart';
import 'package:simpro/core/ui/server_settings_dialog.dart';
import 'package:simpro/core/ui/spotlight_tutorial_overlay.dart';
import 'package:simpro/features/authentication/data/models/authentication_model.dart';
import 'package:simpro/features/authentication/domain/entities/auth_error.dart';
import 'package:simpro/features/authentication/domain/entities/authentication.dart';
import 'package:simpro/features/authentication/presentation/pages/startup_welcome_page.dart';
import 'package:simpro/features/authentication/presentation/widgets/auth_feedback_dialogs.dart';
import 'package:simpro/features/clients/presentation/pages/clients_page.dart';
import 'package:simpro/features/dashboard/domain/entities/dashboard_summary.dart';
import 'package:simpro/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:simpro/features/dashboard/domain/use_cases/get_dashboard_use_case.dart';
import 'package:simpro/features/dashboard/presentation/blocs/dashboard_bloc.dart';
import 'package:simpro/features/dashboard/presentation/blocs/dashboard_event.dart';
import 'package:simpro/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:simpro/features/dashboard/presentation/widgets/dashboard_bottom_nav.dart';
import 'package:simpro/features/dashboard/presentation/widgets/dashboard_role_sections.dart';
import 'package:simpro/features/dashboard/presentation/widgets/dashboard_widgets.dart';
import 'package:simpro/features/equipments/presentation/pages/equipments_page.dart';
import 'package:simpro/features/finance/presentation/pages/finance_page.dart';
import 'package:simpro/features/invoices/data/repositories/invoices_repository.dart';
import 'package:simpro/features/invoices/domain/entities/company_document_entity.dart';
import 'package:simpro/features/invoices/presentation/pages/invoices_page.dart';
import 'package:simpro/features/material_requests/presentation/pages/material_requests_page.dart';
import 'package:simpro/features/materials/presentation/pages/materials_page.dart';
import 'package:simpro/features/notifications/data/repositories/notification_repository.dart';
import 'package:simpro/features/notifications/domain/entities/notification_entity.dart';
import 'package:simpro/features/notifications/presentation/pages/notifications_body.dart';
import 'package:simpro/features/profile/presentation/pages/profile_page.dart';
import 'package:simpro/features/progress/presentation/pages/progress_history_page.dart';
import 'package:simpro/features/progress/presentation/pages/progress_report_page.dart';
import 'package:simpro/features/projects/presentation/pages/projects_page.dart';
import 'package:simpro/features/reports/presentation/pages/reports_export_page.dart';
import 'package:simpro/features/documents/presentation/pages/documents_page.dart';
import 'package:simpro/features/settings/presentation/pages/database_backup_page.dart';
import 'package:simpro/features/settings/presentation/pages/system_settings_page.dart';
import 'package:simpro/features/surveys/presentation/pages/survey_approvals_page.dart';
import 'package:simpro/features/surveys/presentation/pages/survey_submission_page.dart';
import 'package:simpro/features/surveys/presentation/pages/surveys_page.dart';
import 'package:simpro/features/surveys/presentation/widgets/survey_modern_widgets.dart';
import 'package:simpro/features/users/presentation/pages/users_management_page.dart';
import 'package:simpro/main.dart';

class _WidgetTestConnectivity extends ConnectivityService {
  _WidgetTestConnectivity() : super(Connectivity());

  @override
  bool get isOnline => true;

  @override
  Future<bool> checkOnline() async => true;
}

Future<void> _disposeTestServices(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(Duration.zero);
  await tester.pumpAndSettle();
  await tester.runAsync(AppServices.resetForTesting);
}

class _FakeDashboardRepo implements DashboardRepository {
  Either<String, DashboardSummary> result;
  DashboardSummary? cached;

  _FakeDashboardRepo({required this.result, this.cached});

  @override
  Future<Either<String, DashboardSummary>> getDashboardSummary() async =>
      result;

  @override
  Future<DashboardSummary?> getCachedDashboardSummary() async => cached;
}

class _FakeInvoicesRepo extends InvoicesRepository {
  final List<CompanyDocumentEntity> docs;
  final Map<String, String>? catalogOverride;
  final List<int> togglePaidCalls = [];
  final List<Map<String, dynamic>> createdPayloads = [];

  _FakeInvoicesRepo(this.docs, {this.catalogOverride});

  @override
  Future<InvoicesFetchResult> fetchInvoices({
    String documentType = '',
    String status = '',
    String search = '',
    int? projectId,
  }) async {
    var list = List<CompanyDocumentEntity>.from(docs);
    if (documentType.isNotEmpty) {
      list = list.where((e) => e.documentType == documentType).toList();
    }
    if (status.isNotEmpty) {
      list = list.where((e) => e.status == status).toList();
    }
    if (search.trim().isNotEmpty) {
      final q = search.trim().toLowerCase();
      list = list
          .where(
            (e) =>
                e.documentNumber.toLowerCase().contains(q) ||
                e.recipientName.toLowerCase().contains(q),
          )
          .toList();
    }
    return InvoicesFetchResult(
      items: list,
      stats: CompanyDocumentStats(
        totalCount: docs.length,
        paidCount: docs.where((d) => d.isPaid).length,
        unpaidCount: docs.where((d) => !d.isPaid).length,
        totalAmount: docs.fold<double>(0, (s, e) => s + e.totalAmount),
      ),
      catalogLabels:
          catalogOverride ??
          const {
            'invoice': 'Invoice',
            'receipt': 'Kwitansi',
            'spk': 'Surat Perintah Kerja',
          },
    );
  }

  @override
  Future<CompanyDocumentEntity> createDocument({
    required String documentType,
    int? projectId,
    int? referenceInvoiceId,
    String? documentNumber,
    String? subject,
    required String issuedDate,
    String? dueDate,
    required String recipientName,
    String? recipientAddress,
    required List<CompanyDocumentItemEntity> items,
    double? receiptAmount,
    double discountPercent = 0,
    double taxPercent = 0,
    double taxAmount = 0,
    String status = 'unpaid',
    String? paymentMethod,
    String? billingCategory,
    String? notes,
    List<CustomFieldEntry> customFields = const [],
    String? signatureFilePath,
    String? legalisirFilePath,
  }) async {
    final subtotal = (documentType == 'receipt' && items.isEmpty)
        ? (receiptAmount ?? 0)
        : items.fold<double>(0, (s, e) => s + e.lineTotal);
    final discAmt = subtotal * (discountPercent / 100);
    final total = (subtotal - discAmt) + taxAmount;
    createdPayloads.add({
      'document_type': documentType,
      'document_number': documentNumber,
      'subject': subject,
      'recipient_name': recipientName,
      'items': items,
      'discount_percent': discountPercent,
      'tax_percent': taxPercent,
      'tax_amount': taxAmount,
      'total': total,
      'payment_method': paymentMethod,
      'billing_category': billingCategory,
      'custom_fields': customFields,
      'notes': notes,
    });
    final doc = CompanyDocumentEntity(
      id: 900 + docs.length,
      documentType: documentType,
      typeLabel: catalogOverride?[documentType] ?? documentType,
      documentNumber: documentNumber ?? 'INV-000001',
      subject: subject ?? '',
      issuedDate: issuedDate,
      recipientName: recipientName,
      subtotal: subtotal,
      discountPercent: discountPercent,
      discountAmount: discAmt,
      taxPercent: taxPercent,
      taxAmount: taxAmount,
      totalAmount: total,
      status: status,
      statusLabel: status == 'paid' ? 'Lunas' : 'Belum Lunas',
      paymentMethod: paymentMethod,
      billingCategory: billingCategory,
      items: items,
      customFields: customFields,
      notes: notes ?? '',
    );
    docs.add(doc);
    return doc;
  }

  @override
  Future<CompanyDocumentEntity> updateDocument(
    int id, {
    required String documentType,
    int? projectId,
    int? referenceInvoiceId,
    String? documentNumber,
    String? subject,
    required String issuedDate,
    String? dueDate,
    required String recipientName,
    String? recipientAddress,
    required List<CompanyDocumentItemEntity> items,
    double? receiptAmount,
    double discountPercent = 0,
    double taxPercent = 0,
    double taxAmount = 0,
    String status = 'unpaid',
    String? paymentMethod,
    String? billingCategory,
    String? notes,
    List<CustomFieldEntry> customFields = const [],
    String? signatureFilePath,
    String? legalisirFilePath,
  }) async {
    return createDocument(
      documentType: documentType,
      projectId: projectId,
      referenceInvoiceId: referenceInvoiceId,
      documentNumber: documentNumber,
      subject: subject,
      issuedDate: issuedDate,
      dueDate: dueDate,
      recipientName: recipientName,
      recipientAddress: recipientAddress,
      items: items,
      receiptAmount: receiptAmount,
      discountPercent: discountPercent,
      taxPercent: taxPercent,
      taxAmount: taxAmount,
      status: status,
      paymentMethod: paymentMethod,
      billingCategory: billingCategory,
      notes: notes,
      customFields: customFields,
      signatureFilePath: signatureFilePath,
      legalisirFilePath: legalisirFilePath,
    );
  }

  @override
  Future<CompanyDocumentEntity> fetchDetail(int id) async =>
      docs.firstWhere((e) => e.id == id);

  @override
  Future<({CompanyDocumentEntity document, String message})> togglePaid(
    int id,
  ) async {
    togglePaidCalls.add(id);
    final idx = docs.indexWhere((e) => e.id == id);
    final old = docs[idx];
    final nextStatus = old.isPaid ? 'unpaid' : 'paid';
    final updated = old.copyWith(
      status: nextStatus,
      statusLabel: nextStatus == 'paid' ? 'Lunas' : 'Belum Lunas',
    );
    docs[idx] = updated;
    return (document: updated, message: 'Status diperbarui menjadi Lunas.');
  }
}

class _FakeNotificationRepo implements NotificationRepository {
  final List<AppNotificationEntity> items;
  final List<String> markAsReadCalls = [];
  int markAllReadCalls = 0;

  _FakeNotificationRepo(this.items);

  @override
  Future<NotificationPageResult> fetchNotifications({
    bool unreadOnly = false,
  }) async {
    final visible = unreadOnly
        ? items.where((e) => !e.isRead).toList()
        : List<AppNotificationEntity>.from(items);
    final unread = items.where((e) => !e.isRead).length;
    return NotificationPageResult(items: visible, unreadCount: unread);
  }

  @override
  Future<int> unreadCount() async => items.where((e) => !e.isRead).length;

  @override
  Future<int?> markAsRead(String id) async {
    markAsReadCalls.add(id);
    for (var i = 0; i < items.length; i++) {
      if (items[i].id == id) {
        items[i] = items[i].copyWith(isRead: true);
      }
    }
    return items.where((e) => !e.isRead).length;
  }

  @override
  Future<int> markAllAsRead() async {
    markAllReadCalls++;
    for (var i = 0; i < items.length; i++) {
      items[i] = items[i].copyWith(isRead: true);
    }
    return 0;
  }
}

void main() {
  SpotlightTutorialOverlay.autoShowEnabled = false;

  testWidgets(
    'Auth page shows Welcome intro then transitions smoothly to Login form',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      expect(AppConfig.baseUrl, 'http://127.0.0.1:8080/api/v1');

      await tester.pumpWidget(const SimproApp());
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('SIMPRO'), findsOneWidget);
      expect(find.text('Sistem Informasi Manajemen Proyek'), findsOneWidget);
      expect(find.text('CV. Arthamas Graha'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 2200));
      await tester.pump(const Duration(milliseconds: 700));

      expect(find.text('SIMPRO'), findsOneWidget);
      expect(find.text('CV. Arthamas Graha Login'), findsOneWidget);
      expect(find.text('USERNAME'), findsOneWidget);
      expect(find.text('KATA SANDI'), findsOneWidget);
      expect(find.text('MASUK'), findsOneWidget);

      await tester.tap(find.text('MASUK'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('Data Login Belum Valid'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);

      await tester.tap(find.text('Coba Lagi'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.text('Data Login Belum Valid'), findsNothing);
    },
  );

  testWidgets(
    'StartupWelcomePage shows Welcome screen for logged-in user and routes to DashboardPage',
    (WidgetTester tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final services = AppServices.initForTesting(
        db: db,
        tokenStore: MemoryTokenStore('tok-welcome-session'),
        connectivity: _WidgetTestConnectivity(),
        httpClient: MockClient((req) async {
          return http.Response(jsonEncode({'data': {}}), 200);
        }),
      );
      services.currentUserNotifier.value = const AuthenticationModel(
        id: 1,
        name: 'Pemilik Perusahaan',
        username: 'owner',
        role: 'owner',
        roleLabel: 'Pemilik Perusahaan',
        isOwner: true,
        token: 'tok-welcome-session',
        permissions: [AppPermissions.dashboardView],
      );

      await tester.pumpWidget(
        const SimproApp(initialRoute: StartupWelcomePage.routeName),
      );
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('SIMPRO'), findsOneWidget);
      expect(find.text('Sistem Informasi Manajemen Proyek'), findsOneWidget);
      expect(find.text('CV. Arthamas Graha'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pumpAndSettle();

      expect(find.byType(DashboardPage), findsOneWidget);
      expect(find.text('CV. Arthamas Graha Login'), findsNothing);

      await _disposeTestServices(tester);
    },
  );

  testWidgets('AuthFeedbackDialogs shows animated Success and Failure popups', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(
                  onPressed: () => AuthFeedbackDialogs.showSuccess(
                    context,
                    user: const Authentication(
                      id: 1,
                      name: 'Owner',
                      username: 'owner',
                      role: 'owner',
                      roleLabel: 'Pemilik Sistem (Owner)',
                      isOwner: true,
                      token: 'tok',
                    ),
                  ),
                  child: const Text('TriggerSuccess'),
                ),
                TextButton(
                  onPressed: () => AuthFeedbackDialogs.showFailure(
                    context,
                    error: AuthError.fromException(
                      const ApiException(
                        'Username atau password yang Anda masukkan salah.',
                        statusCode: 401,
                      ),
                    ),
                  ),
                  child: const Text('TriggerFail'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('TriggerSuccess'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Login Berhasil'), findsOneWidget);
    expect(find.text('Mohon tunggu selama 3 detik...'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Login Berhasil'), findsNothing);

    await tester.tap(find.text('TriggerFail'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Data Login Tidak Sesuai'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
  });

  group('AuthError classification handles all API & network errors', () {
    test(
      'maps HTTP 401, 403, 404, 422, 429, 500, 502 token errors cleanly',
      () {
        expect(
          AuthError.fromException(
            const ApiException('Salah', statusCode: 401),
          ).kind,
          AuthErrorKind.invalidCredentials,
        );
        expect(
          AuthError.fromException(
            const ApiException('Ditolak', statusCode: 403),
          ).kind,
          AuthErrorKind.forbidden,
        );
        final err404 = AuthError.fromException(
          const ApiException('Not found', statusCode: 404),
        );
        expect(err404.kind, AuthErrorKind.endpointNotFound);
        expect(err404.canAdjustServer, isTrue);

        expect(
          AuthError.fromException(
            const ApiException('Invalid', statusCode: 422),
          ).kind,
          AuthErrorKind.validation,
        );
        expect(
          AuthError.fromException(
            const ApiException('Throttle', statusCode: 429),
          ).kind,
          AuthErrorKind.rateLimited,
        );
        expect(
          AuthError.fromException(
            const ApiException('ISE', statusCode: 500),
          ).kind,
          AuthErrorKind.serverError,
        );
        expect(
          AuthError.fromException(
            const ApiException(
              'Respons login tidak valid (token kosong).',
              statusCode: 502,
            ),
          ).kind,
          AuthErrorKind.invalidResponse,
        );
      },
    );

    test(
      'maps network timeout, offline, FormatException, and unknown errors',
      () {
        final timeoutErr = AuthError.fromException(
          ApiException.network('Koneksi ke server timeout.'),
        );
        expect(timeoutErr.kind, AuthErrorKind.networkTimeout);
        expect(timeoutErr.canAdjustServer, isTrue);

        final offlineErr = AuthError.fromException(ApiException.network());
        expect(offlineErr.kind, AuthErrorKind.networkOffline);
        expect(offlineErr.canAdjustServer, isTrue);

        expect(
          AuthError.fromException(TimeoutException('timed out')).kind,
          AuthErrorKind.networkTimeout,
        );
        expect(
          AuthError.fromException(const FormatException('bad json')).kind,
          AuthErrorKind.invalidResponse,
        );
        expect(
          AuthError.fromException(StateError('unexpected')).kind,
          AuthErrorKind.unknown,
        );
      },
    );
  });

  group('Dynamic role DashboardPage UI', () {
    testWidgets(
      'Owner sees full dashboard header, regular date, 16:9 card, and finance/admin routes',
      (WidgetTester tester) async {
        const owner = Authentication(
          id: 1,
          name: 'Pemilik Perusahaan',
          username: 'owner',
          role: 'owner',
          roleLabel: 'Pemilik Sistem (Owner)',
          isOwner: true,
          token: 'tok-owner',
        );
        final bloc = DashboardBloc(
          getDashboardUseCase: GetDashboardUseCase(
            _FakeDashboardRepo(
              result: Right(
                const DashboardSummary(
                  activeProjects: 4,
                  finishedProjects: 2,
                  totalProjects: 6,
                  availableEquipmentsCount: 8,
                  borrowedEquipmentsCount: 1,
                  pendingSurveysCount: 3,
                  unreadNotificationsCount: 5,
                  totalBudgetValue: 800000000,
                  totalSpentValue: 320000000,
                  totalRemainingBudgetValue: 480000000,
                  totalRab: 'Rp 800.000.000',
                  realisasiBiaya: 'Rp 320.000.000',
                  sisaAnggaran: 'Rp 480.000.000',
                  realisasiPercent: 40.0,
                  budgetStatus: 'Aman',
                  capabilities: {
                    'can_view_projects': true,
                    'can_view_finance': true,
                    'can_approve_surveys': true,
                    'can_view_activities': true,
                  },
                  widgets: {
                    'kpi_cards': true,
                    'kpi_finance': true,
                    'projects_progress': true,
                    'budget_status': true,
                    'expenses_category': true,
                    'survey_approvals': true,
                    'activities': true,
                  },
                  projectProgress: [
                    ProjectProgressItem(
                      id: 1,
                      projectName: 'Apartemen Harmoni',
                      progressFisik: 75,
                      rab: 'Rp 500 Jt',
                      realisasi: 'Rp 220 Jt',
                      realisasiPercent: 44,
                    ),
                    ProjectProgressItem(
                      id: 2,
                      projectName: 'Proyek Dua',
                      progressFisik: 60,
                    ),
                    ProjectProgressItem(
                      id: 3,
                      projectName: 'Proyek Tiga',
                      progressFisik: 45,
                    ),
                    ProjectProgressItem(
                      id: 4,
                      projectName: 'Proyek Empat',
                      progressFisik: 30,
                    ),
                    ProjectProgressItem(
                      id: 5,
                      projectName: 'Proyek Lima',
                      progressFisik: 20,
                    ),
                  ],
                  expenseCategories: [
                    ExpenseCategoryItem(
                      category: 'Material Bangunan',
                      amount: 220000000,
                      amountFormatted: 'Rp 220.000.000',
                      color: Color(0xFF1D4ED8),
                    ),
                    ExpenseCategoryItem(
                      category: 'Upah Pekerja',
                      amount: 100000000,
                      amountFormatted: 'Rp 100.000.000',
                      color: Color(0xFF059669),
                    ),
                  ],
                  recentActivities: [
                    DashboardActivityItem(
                      id: 1,
                      user: 'Owner (Owner)',
                      action: 'memperbarui progres fisik Apartemen Harmoni',
                      target: 'Proyek',
                      timeAgo: '5 minutes ago',
                    ),
                  ],
                ),
              ),
            ),
          ),
        )..add(const DashboardLoadRequested());
        addTearDown(bloc.close);

        await tester.pumpWidget(
          MaterialApp(
            home: DashboardPage(
              dashboardBloc: bloc,
              userOverride: owner,
              currentDateOverride: DateTime(2026, 11, 28),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Header: search bar mengambang, pill status, tombol notifikasi + badge, serta nama lengkap & peran + tanggal
        final usernameFinder = find.text('Pemilik Perusahaan');
        expect(usernameFinder, findsOneWidget);
        final usernameText = tester.widget<Text>(usernameFinder);
        expect(usernameText.style?.fontWeight, FontWeight.w700);
        expect(
          find.textContaining(
            'Pemilik Perusahaan · Sabtu, 28 November 2026',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('dashboard_home_search')), findsOneWidget);
        expect(find.byKey(const Key('dashboard_status_pill')), findsNothing);
        expect(find.byKey(const Key('dashboard_notif_button')), findsOneWidget);
        expect(find.byIcon(Icons.refresh_rounded), findsNothing);
        expect(find.text('5'), findsWidgets);

        // Kartu mengambang tengah (ala GoPay bar): Total RAB digit penuh + 3 tombol aksi cepat
        final floatingBar = find.byKey(
          const Key('dashboard_floating_summary_bar'),
        );
        expect(floatingBar, findsOneWidget);
        expect(find.text('Total RAB'), findsOneWidget);
        expect(find.text('Rp 800.000.000'), findsWidgets);
        expect(
          find.descendant(of: floatingBar, matching: find.text('Keuangan')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: floatingBar, matching: find.text('Validasi')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: floatingBar, matching: find.text('Laporan')),
          findsOneWidget,
        );
        expect(find.text('Live API'), findsNothing);
        expect(find.text('Data Cache'), findsNothing);

        // Grid layanan 4x2 ala Gojek: 7 layanan teratas + slot ke-8 tombol bulat "Lainnya"
        final scaffoldFinder = find.byType(DashboardAccessiblePagesScaffold);
        expect(scaffoldFinder, findsOneWidget);
        expect(find.text('OPERASIONAL PROYEK'), findsNothing);
        expect(find.text('LOGISTIK & ASET'), findsNothing);

        final homeGridFinder = find
            .descendant(of: scaffoldFinder, matching: find.byType(GridView))
            .first;
        final homeGrid = tester.widget<GridView>(homeGridFinder);
        final gridDelegate =
            homeGrid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
        expect(gridDelegate.crossAxisCount, 4);
        for (final expectedLabel in const [
          'Proyek',
          'Progres',
          'Survei',
          'Pengajuan Survei',
          'Validasi Survei',
          'Klien',
          'Stok Gudang',
          'Lainnya',
        ]) {
          expect(
            find.descendant(
              of: homeGridFinder,
              matching: find.text(expectedLabel),
            ),
            findsOneWidget,
            reason:
                'Owner harus melihat "$expectedLabel" langsung di grid 4x2 beranda',
          );
        }
        expect(
          find.descendant(
            of: homeGridFinder,
            matching: find.text('Pengaturan'),
          ),
          findsNothing,
        );

        // Strip info dinamis & seksi Proyek Sedang Berjalan horizontal (hanya progress bar & angka, tanpa RAB)
        expect(
          find.byKey(const Key('dashboard_dynamic_info_strip')),
          findsOneWidget,
        );
        expect(find.text('Proyek Sedang Berjalan'), findsOneWidget);
        final horizontalProjects = find.byType(
          DashboardHorizontalProjectsStrip,
        );
        expect(
          find.descendant(of: horizontalProjects, matching: find.text('75%')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: horizontalProjects,
            matching: find.textContaining('RAB '),
          ),
          findsNothing,
        );

        // Ketuk search bar di Beranda -> tetap di Beranda & muncul UI search sheet
        await tester.tap(find.byKey(const Key('dashboard_home_search')));
        await tester.pumpAndSettle();
        expect(find.byType(ModulesDirectoryBody), findsNothing);
        expect(
          find.byKey(const Key('dashboard_home_search_input')),
          findsOneWidget,
        );
        await tester.enterText(
          find.byKey(const Key('dashboard_home_search_input')),
          'Keuangan',
        );
        await tester.pumpAndSettle();
        expect(find.text('Keuangan Proyek'), findsOneWidget);
        await tester.tap(find.byKey(const Key('dashboard_home_search_close')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('dashboard_home_search_input')),
          findsNothing,
        );

        // Ketuk "Lainnya" -> muncul Scaffold ~3/4 layar tanpa menggeser background DashboardPage
        final posBeforeSheet = tester.getTopLeft(find.byType(DashboardPage));
        await tester.ensureVisible(
          find.byKey(const Key('dashboard_see_all_pages')),
        );
        await tester.tap(find.byKey(const Key('dashboard_see_all_pages')));
        await tester.pumpAndSettle();

        expect(tester.getTopLeft(find.byType(DashboardPage)), posBeforeSheet);
        final sheetFinder = find.byType(AllAccessiblePagesScreen);
        expect(sheetFinder, findsOneWidget);
        expect(
          find.descendant(
            of: sheetFinder,
            matching: find.byKey(const Key('all_pages_grid_view')),
          ),
          findsOneWidget,
        );
        final gridWidget = tester.widget<GridView>(
          find.byKey(const Key('all_pages_grid_view')),
        );
        final delegate =
            gridWidget.gridDelegate
                as SliverGridDelegateWithFixedCrossAxisCount;
        expect(delegate.crossAxisCount, anyOf(4, 5));
        expect(
          find.descendant(of: sheetFinder, matching: find.text('Pengaturan')),
          findsOneWidget,
        );

        // Quick search filter & empty state reset inside 4xN grid sheet
        await tester.enterText(
          find.byKey(const Key('all_pages_search_input')),
          'zzzz_tidak_ada',
        );
        await tester.pumpAndSettle();
        expect(find.text('Halaman tidak ditemukan'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('all_pages_reset_search_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: sheetFinder, matching: find.text('Pengaturan')),
          findsOneWidget,
        );
        final fractionBox = tester.widget<FractionallySizedBox>(
          find.descendant(
            of: sheetFinder,
            matching: find.byType(FractionallySizedBox),
          ),
        );
        expect(fractionBox.heightFactor, closeTo(0.75, 0.05));
        expect(find.text('Semua Halaman & Layanan'), findsOneWidget);
        expect(
          find.descendant(of: sheetFinder, matching: find.text('Keuangan')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: sheetFinder, matching: find.text('Pengguna')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: sheetFinder, matching: find.text('Pengaturan')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('all_pages_close_button')));
        await tester.pumpAndSettle();
        expect(find.byType(AllAccessiblePagesScreen), findsNothing);

        // Tiap komponen Dashboard (Halaman & Layanan vs Monitoring/Insight) terpisah oleh jarak
        final mainScrollable = find.byType(Scrollable).first;
        for (
          var step = 0;
          step < 12 && find.text('Monitoring Ringkas').evaluate().isEmpty;
          step++
        ) {
          await tester.drag(mainScrollable, const Offset(0, -100));
          await tester.pumpAndSettle();
        }
        final insightsFinder = find.byType(DashboardSimpleInsightsSection);
        expect(insightsFinder, findsOneWidget);
        expect(
          tester.getBottomLeft(scaffoldFinder).dy,
          lessThan(tester.getTopLeft(insightsFinder).dy),
        );

        // Monitoring web versi mobile untuk owner: KPI, Status Anggaran, Progres Proyek (swipeable), Kategori Pengeluaran
        await tester.scrollUntilVisible(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Status Anggaran'),
          ),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('PROYEK AKTIF'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('PROYEK SELESAI'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Total Anggaran Proyek'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Dana Sudah Terpakai'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Status Anggaran'),
          ),
          findsOneWidget,
        );

        final projectPageView = find.byKey(
          const Key('dashboard_projects_pageview'),
        );
        await tester.ensureVisible(projectPageView);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Progres Proyek'),
          ),
          findsOneWidget,
        );
        expect(projectPageView, findsOneWidget);
        expect(
          find.descendant(of: insightsFinder, matching: find.text('1/5')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: projectPageView,
            matching: find.text('Apartemen Harmoni'),
          ),
          findsOneWidget,
        );
        for (var i = 0; i < 4; i++) {
          await tester.fling(projectPageView, const Offset(-320, 0), 900);
          await tester.pumpAndSettle();
        }
        expect(
          find.descendant(of: insightsFinder, matching: find.text('5/5')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: projectPageView,
            matching: find.text('Proyek Lima'),
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Material Bangunan'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Kategori Pengeluaran'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Material Bangunan'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Total Pengeluaran'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Rp 320.000.000'),
          ),
          findsWidgets,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Rp 220.000.000'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: insightsFinder, matching: find.text('Rp 220 Jt')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Tercatat 2 kategori biaya'),
          ),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Aktivitas Terkini'),
          ),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Aktivitas Terkini'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('5 mnt lalu'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Logistik sees only logistics card/routes and shows offline previous API cache banner',
      (WidgetTester tester) async {
        const logistik = Authentication(
          id: 6,
          name: 'Budi Logistik',
          username: 'logistik',
          role: 'logistik',
          roleLabel: 'Staf Logistik & Gudang',
          isOwner: false,
          token: 'tok-log',
          permissions: [
            'dashboard.view',
            'projects.view',
            'materials.view',
            'material_requests.view',
            'equipments.view',
          ],
        );
        final cachedLogisticsSummary = DashboardSummary(
          activeProjects: 3,
          finishedProjects: 1,
          totalProjects: 4,
          totalRab: '-',
          realisasiBiaya: '-',
          sisaAnggaran: '-',
          realisasiPercent: 0,
          budgetStatus: 'Aman',
          capabilities: const {
            'can_view_projects': true,
            'can_view_finance': false,
            'can_view_materials': true,
            'can_view_material_requests': true,
            'can_view_equipments': true,
          },
          widgets: const {
            'kpi_cards': true,
            'projects_progress': true,
            'budget_status': false,
            'expenses_category': false,
            'logistics_overview': true,
          },
          operationalStats: const DashboardOperationalStats(
            mrPending: 3,
            warehouseTotal: 22,
            warehouseLowStock: 2,
            equipAvailable: 6,
            equipBorrowed: 1,
          ),
          logisticsOverview: const DashboardLogisticsData(
            recentRequests: [
              LogisticsRequestPreview(
                id: 1,
                materialName: 'Pasir Lumajang',
                materialUnit: 'm3',
                quantity: 8,
                status: 'pending',
                projectName: 'Proyek Ruko',
              ),
            ],
            lowStockItems: [
              LowStockMaterialPreview(
                id: 2,
                name: 'Cat Dasar Putih',
                stock: 2,
                minimumStock: 6,
                unit: 'pail',
              ),
            ],
          ),
          projectProgress: const [],
          expenseCategories: const [],
          isFromCache: true,
          fetchedAt: DateTime(2026, 11, 28, 17, 10),
          cacheReason: 'Koneksi ke server belum terhubung.',
        );

        final bloc = DashboardBloc(
          getDashboardUseCase: GetDashboardUseCase(
            _FakeDashboardRepo(
              cached: cachedLogisticsSummary,
              result: Right(cachedLogisticsSummary),
            ),
          ),
        )..add(const DashboardLoadRequested());
        addTearDown(bloc.close);

        await tester.pumpWidget(
          MaterialApp(
            home: DashboardPage(
              dashboardBloc: bloc,
              userOverride: logistik,
              currentDateOverride: DateTime(2026, 11, 28),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Header + cache fallback banner (auto-refresh berjalan diam-diam tanpa tombol Muat Ulang manual)
        expect(find.text('Budi Logistik'), findsOneWidget);
        expect(
          find.text('Menampilkan data terakhir tersimpan'),
          findsOneWidget,
        );
        expect(find.textContaining('28 Nov 2026, 17:10'), findsOneWidget);

        // Floating summary bar shows Logistics mode, no Live API/Data Cache pill, and hides Executive Finance
        expect(
          find.byKey(const Key('dashboard_floating_summary_bar')),
          findsOneWidget,
        );
        expect(find.text('Gudang & Barang'), findsOneWidget);
        expect(find.text('3 Permintaan'), findsOneWidget);
        expect(find.text('Total RAB'), findsNothing);
        expect(find.text('Live API'), findsNothing);
        expect(find.text('Data Cache'), findsNothing);

        // Accessible routes & detail cards scoped to logistik only (4-column icon+title grid)
        final scaffoldFinder = find.byType(DashboardAccessiblePagesScaffold);
        await tester.scrollUntilVisible(
          find.descendant(
            of: scaffoldFinder,
            matching: find.text('Stok Gudang'),
          ),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.descendant(
            of: scaffoldFinder,
            matching: find.text('Stok Gudang'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: scaffoldFinder,
            matching: find.text('Material Proyek'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: scaffoldFinder,
            matching: find.text('Pengajuan Material'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: scaffoldFinder,
            matching: find.text('Alat Berat'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: scaffoldFinder,
            matching: find.text('Validasi Material'),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: scaffoldFinder,
            matching: find.text('Validasi Survei'),
          ),
          findsNothing,
        );
        await tester.scrollUntilVisible(
          find.text('Cat Dasar Putih'),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        final insightsFinder = find.byType(DashboardSimpleInsightsSection);
        expect(insightsFinder, findsOneWidget);
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Pasir Lumajang'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Cat Dasar Putih'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: scaffoldFinder, matching: find.text('Keuangan')),
          findsNothing,
        );
        expect(
          find.descendant(of: scaffoldFinder, matching: find.text('Pengguna')),
          findsNothing,
        );
        expect(
          find.descendant(of: insightsFinder, matching: find.text('TOTAL RAB')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('REALISASI BIAYA'),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Status Anggaran'),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Kategori Pengeluaran'),
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Activities filter sheet shows specific sort, period, and module filters',
      (WidgetTester tester) async {
        final now = DateTime.now();
        final items = [
          DashboardActivityItem(
            id: 1,
            user: 'Owner Pertama',
            action: 'membuat proyek gedung',
            target: 'Proyek',
            timeAgo: '10 hari lalu',
            createdAt: now.subtract(const Duration(days: 10)).toIso8601String(),
          ),
          DashboardActivityItem(
            id: 2,
            user: 'Admin Kedua',
            action: 'mencatat transaksi material',
            target: 'Keuangan',
            timeAgo: 'Baru saja',
            createdAt: now.toIso8601String(),
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () =>
                      showDashboardActivitiesFilterSheet(context, items),
                  child: const Text('BukaFilter'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('BukaFilter'));
        await tester.pumpAndSettle();

        expect(find.text('Filter Aktivitas Sistem'), findsOneWidget);
        expect(find.widgetWithText(ChoiceChip, 'Semua'), findsOneWidget);
        expect(find.widgetWithText(ChoiceChip, 'Operasional'), findsOneWidget);
        expect(
          find.widgetWithText(ChoiceChip, 'Akses & Sistem'),
          findsOneWidget,
        );
        expect(find.text('Terbaru'), findsOneWidget);
        expect(find.text('Terlama'), findsOneWidget);
        expect(find.text('Semua Waktu'), findsOneWidget);
        expect(find.text('Hari Ini'), findsOneWidget);
        expect(find.text('7 Hari'), findsOneWidget);
        expect(find.text('30 Hari'), findsOneWidget);

        await tester.ensureVisible(find.text('Terlama'));
        await tester.tap(find.text('Terlama'));
        await tester.pumpAndSettle();
        expect(find.text('Owner Pertama'), findsOneWidget);

        await tester.ensureVisible(find.text('Hari Ini'));
        await tester.tap(find.text('Hari Ini'));
        await tester.pumpAndSettle();
        expect(find.text('Admin Kedua'), findsOneWidget);
        expect(find.text('Owner Pertama'), findsNothing);

        const loginAct = DashboardActivityItem(
          id: 99,
          user: 'Owner',
          action: 'Login berhasil (flutter_android) dari IP 192.168.1.55',
          target: 'Autentikasi',
          timeAgo: 'Baru saja',
        );
        expect(
          loginAct.displayAction(showIpAddress: false),
          isNot(contains('flutter_android')),
        );
        expect(
          loginAct.displayAction(showIpAddress: false),
          isNot(contains('192.168.1.55')),
        );
        expect(
          loginAct.displayAction(showIpAddress: true),
          contains('192.168.1.55'),
        );
        expect(
          loginAct.displayAction(showIpAddress: true),
          contains('Aplikasi Mobile'),
        );
      },
    );

    testWidgets(
      'Notification bell smoothly transitions with back button, mark-as-read updates UI & footer stays clear on scroll, plus Modul/Profil/Concave footer',
      (WidgetTester tester) async {
        const owner = Authentication(
          id: 1,
          name: 'Owner Test',
          username: 'owner',
          role: 'owner',
          roleLabel: 'Pemilik Sistem (Owner)',
          isOwner: true,
          token: 'tok-owner',
          permissions: [
            'dashboard.view',
            'projects.view',
            'finance.view',
            'materials.view',
          ],
        );
        final summary = DashboardSummary(
          activeProjects: 2,
          finishedProjects: 1,
          totalProjects: 3,
          totalRab: 'Rp 500 Jt',
          realisasiBiaya: 'Rp 200 Jt',
          sisaAnggaran: 'Rp 300 Jt',
          realisasiPercent: 40,
          budgetStatus: 'Aman',
          unreadNotificationsCount: 2,
          capabilities: const {'can_view_projects': true},
          widgets: const {'kpi_cards': true},
          projectProgress: const [],
          expenseCategories: const [],
        );
        final bloc = DashboardBloc(
          getDashboardUseCase: GetDashboardUseCase(
            _FakeDashboardRepo(result: Right(summary)),
          ),
        )..add(const DashboardLoadRequested());
        addTearDown(bloc.close);

        final fakeNotifRepo = _FakeNotificationRepo([
          for (var i = 1; i <= 8; i++)
            AppNotificationEntity(
              id: 'n$i',
              type: 'system',
              title: 'Notif $i',
              message:
                  'Pesan pemberitahuan sistem ke-$i untuk simulasi scroll.',
              targetType: i == 1 ? 'project' : null,
              isRead: i > 2,
              timeAgo: '$i mnt lalu',
            ),
        ]);

        await tester.pumpWidget(
          MaterialApp(
            home: DashboardPage(
              dashboardBloc: bloc,
              userOverride: owner,
              currentDateOverride: DateTime(2026, 11, 28),
              notificationRepositoryOverride: fakeNotifRepo,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Footer modern menyatu (docked) dengan sudut kanan-kiri atas membulat, warna putih solid tanpa gradient/BackdropFilter
        final footerFinder = find.byType(DashboardBottomNavBar);
        expect(footerFinder, findsOneWidget);
        expect(
          find.descendant(
            of: footerFinder,
            matching: find.byType(BackdropFilter),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: footerFinder,
            matching: find.byType(AnimatedAlign),
          ),
          findsOneWidget,
        );
        final footerSurface = tester.widget<DecoratedBox>(
          find
              .descendant(of: footerFinder, matching: find.byType(DecoratedBox))
              .first,
        );
        final footerDeco = footerSurface.decoration as BoxDecoration;
        expect(footerDeco.gradient, isNull);
        expect(footerDeco.color, AppColors.surface);
        expect(
          footerDeco.borderRadius,
          const BorderRadius.vertical(top: Radius.circular(22)),
        );

        final activeLabelStyle = tester.widget<AnimatedDefaultTextStyle>(
          find
              .ancestor(
                of: find.descendant(
                  of: footerFinder,
                  matching: find.text('Beranda'),
                ),
                matching: find.byType(AnimatedDefaultTextStyle),
              )
              .first,
        );
        expect(activeLabelStyle.style.color, AppColors.primary);
        final activeIcon = tester.widget<Icon>(
          find.descendant(
            of: footerFinder,
            matching: find.byIcon(Icons.home_rounded),
          ),
        );
        expect(activeIcon.color, AppColors.primary);
        final activePill = tester.widget<AnimatedContainer>(
          find
              .descendant(
                of: footerFinder,
                matching: find.byType(AnimatedContainer),
              )
              .first,
        );
        final activeDeco = activePill.decoration as BoxDecoration;
        expect(activeDeco.color, AppColors.primarySoft);

        // Ketuk ikon lonceng notifikasi -> transisi halus ke halaman Notifikasi + tombol Kembali di kiri atas
        await tester.tap(find.byKey(const Key('dashboard_notif_button')));
        await tester.pump(const Duration(milliseconds: 140));
        await tester.pumpAndSettle();

        expect(find.byType(NotificationsBody), findsOneWidget);
        expect(
          find.byKey(const Key('dashboard_tab_back_button')),
          findsOneWidget,
        );
        final unreadDotFinder = find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.constraints?.maxWidth == 8 &&
              w.constraints?.maxHeight == 8 &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).shape == BoxShape.circle,
        );
        expect(find.text('Belum Dibaca (2)'), findsOneWidget);
        expect(unreadDotFinder, findsNWidgets(2));

        // Ketuk 1 item belum dibaca -> otomatis ditandai terbaca & jumlah tab Belum Dibaca berkurang
        await tester.tap(find.text('Notif 2'));
        await tester.pumpAndSettle();
        expect(fakeNotifRepo.markAsReadCalls, ['n2']);
        expect(find.text('Belum Dibaca (1)'), findsOneWidget);
        expect(unreadDotFinder, findsOneWidget);

        // Tandai semua dibaca -> seluruh notifikasi ditandai terbaca
        await tester.tap(
          find.byKey(const Key('notifications_mark_all_read_button')),
        );
        await tester.pumpAndSettle();
        expect(fakeNotifRepo.markAllReadCalls, 1);
        expect(find.text('Belum Dibaca'), findsOneWidget);
        expect(unreadDotFinder, findsNothing);

        // Gulir sampai paling bawah -> item terakhir berhenti di atas footer (tidak terpotong footer)
        final notifScroll = find.descendant(
          of: find.byType(NotificationsBody),
          matching: find.byType(ListView),
        );
        await tester.drag(notifScroll, const Offset(0, -1200));
        await tester.pumpAndSettle();
        final lastNotifFinder = find.text('Notif 8');
        expect(lastNotifFinder, findsOneWidget);
        expect(
          tester.getBottomLeft(lastNotifFinder).dy,
          lessThan(tester.getTopLeft(footerFinder).dy),
        );

        // Ketuk tombol Kembali di kiri atas -> kembali ke Beranda
        await tester.tap(find.byKey(const Key('dashboard_tab_back_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('dashboard_floating_summary_bar')),
          findsOneWidget,
        );

        // Pindah ke tab Modul -> tombol back tampil di kiri atas & grid Layanan Utama + Sistem tampil rapi
        await tester.tap(
          find.descendant(of: footerFinder, matching: find.text('Modul')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ModulesDirectoryBody), findsOneWidget);
        expect(
          find.byKey(const Key('dashboard_tab_back_button')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(ModulesDirectoryBody),
            matching: find.text('Proyek'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('dashboard_tab_back_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('dashboard_floating_summary_bar')),
          findsOneWidget,
        );

        // Pindah ke tab Profil -> desain sederhana & modern, form kata sandi terlipat rapi secara default
        await tester.tap(
          find.descendant(of: footerFinder, matching: find.text('Profil')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ProfileBody), findsOneWidget);
        expect(find.text('Ubah Kata Sandi'), findsOneWidget);
        expect(find.text('KATA SANDI SAAT INI *'), findsNothing);
        final passwordRow = find.byKey(
          const Key('profile_toggle_password_form'),
        );
        await Scrollable.ensureVisible(
          tester.element(passwordRow),
          alignment: 0.4,
        );
        await tester.pumpAndSettle();
        await tester.tap(passwordRow);
        await tester.pumpAndSettle();
        expect(find.text('KATA SANDI SAAT INI *'), findsOneWidget);
      },
    );

    testWidgets(
      'InvoicesPage lists documents, filters by status & type, toggles paid status, and opens detail sheet',
      (WidgetTester tester) async {
        final fakeRepo = _FakeInvoicesRepo([
          const CompanyDocumentEntity(
            id: 101,
            documentType: 'invoice',
            typeLabel: 'Invoice',
            documentNumber: 'INV/001/XI/2026',
            subject: 'Termin Pekerjaan Struktur',
            issuedDate: '2026-11-20',
            recipientName: 'PT Maju Bersama',
            totalAmount: 150000000,
            status: 'unpaid',
            statusLabel: 'Belum Lunas',
            projectId: 5,
            projectName: 'Apartemen Harmoni',
            items: [
              CompanyDocumentItemEntity(
                description: 'Pekerjaan Pondasi',
                qty: 1,
                unit: 'paket',
                unitPrice: 150000000,
              ),
            ],
          ),
          const CompanyDocumentEntity(
            id: 102,
            documentType: 'receipt',
            typeLabel: 'Kwitansi',
            documentNumber: 'KWT/002/XI/2026',
            issuedDate: '2026-11-22',
            recipientName: 'CV Sinar Karya',
            totalAmount: 45000000,
            status: 'paid',
            statusLabel: 'Lunas',
          ),
        ]);

        await tester.pumpWidget(
          MaterialApp(
            home: InvoicesPage(repository: fakeRepo, canCreateOverride: true),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Invoice & Kwitansi'), findsOneWidget);
        expect(find.textContaining('INV/001/XI/2026'), findsOneWidget);
        expect(find.text('1 Dokumen'), findsAtLeastNWidgets(1));

        await tester.scrollUntilVisible(
          find.textContaining('KWT/002/XI/2026'),
          160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.textContaining('KWT/002/XI/2026'), findsOneWidget);
        expect(find.text('LUNAS'), findsWidgets);

        // Toggle Lunas
        await tester.ensureVisible(
          find.byKey(const Key('invoice_toggle_paid_101')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('invoice_toggle_paid_101')));
        await tester.pumpAndSettle();
        expect(find.text('Tandai Dokumen Lunas?'), findsOneWidget);
        await tester.tap(find.byKey(const Key('invoice_confirm_toggle_paid')));
        await tester.pumpAndSettle();
        expect(fakeRepo.togglePaidCalls, [101]);
        await tester.scrollUntilVisible(
          find.text('0 Dokumen'),
          -160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('0 Dokumen'), findsOneWidget);
        expect(find.text('2 Dokumen'), findsAtLeastNWidgets(1));

        // Filter berdasar jenis Kwitansi melalui menu pil jenis yang ringkas
        await tester.ensureVisible(
          find.byKey(const Key('invoice_type_filter_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('invoice_type_filter_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kwitansi').last);
        await tester.pumpAndSettle();
        expect(find.textContaining('KWT/002/XI/2026'), findsOneWidget);
        expect(find.textContaining('INV/001/XI/2026'), findsNothing);

        // Reset filter & buka Detail Sheet (~72% layar, tidak penuh menutupi latar)
        await tester.tap(find.byKey(const Key('invoice_type_filter_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Semua Jenis').last);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('invoice_card_save_pdf_101')),
          findsOneWidget,
        );
        await tester.tap(find.text('PT Maju Bersama'));
        await tester.pumpAndSettle();
        final detailBox = tester.widget<FractionallySizedBox>(
          find.byType(FractionallySizedBox).last,
        );
        expect(detailBox.heightFactor, closeTo(0.72, 0.05));
        expect(find.text('Pekerjaan Pondasi'), findsOneWidget);
        final detailScrollable = find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('Arsip ke Proyek'),
          120,
          scrollable: detailScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('Arsip ke Proyek'), findsOneWidget);
        expect(
          find.byKey(const Key('invoice_detail_save_pdf_button')),
          findsOneWidget,
        );

        // Tutup Detail Sheet lalu buka & tutup Sheet Buat Dokumen (~72% layar, aman dispose controller)
        Navigator.of(tester.element(find.text('Arsip ke Proyek'))).pop();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('invoices_create_button')));
        await tester.pumpAndSettle();
        expect(find.text('Buat Dokumen Baru'), findsOneWidget);
        final createBox = tester.widget<FractionallySizedBox>(
          find.byType(FractionallySizedBox).last,
        );
        expect(createBox.heightFactor, closeTo(0.72, 0.05));
        final sheetScrollable = find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.byKey(const Key('create_invoice_advanced_toggle')),
          120,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('create_invoice_advanced_toggle')),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Catatan Tambahan'),
          120,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('Catatan Tambahan'), findsOneWidget);

        await tester.tap(find.byKey(const Key('create_invoice_close_button')));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pumpAndSettle();
        expect(find.text('Buat Dokumen Baru'), findsNothing);
      },
    );

    testWidgets(
      'SimproApp.buildSlideRoute uses paired slide-in and slide-out transitions on push and pop',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            onGenerateRoute: (settings) {
              if (settings.name == '/second') {
                return SimproApp.buildSlideRoute(
                  (_) => Scaffold(
                    appBar: AppBar(title: const Text('Halaman Kedua')),
                    body: const Center(child: Text('Konten Kedua')),
                  ),
                  settings: settings,
                );
              }
              return SimproApp.buildSlideRoute(
                (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pushNamed(context, '/second'),
                      child: const Text('Buka Kedua'),
                    ),
                  ),
                ),
                settings: settings,
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Buka Kedua'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        // Kedua halaman sedang beranimasi slide-in & slide-out secara bersamaan
        expect(find.byType(SlideTransition), findsWidgets);
        await tester.pumpAndSettle();
        expect(find.text('Konten Kedua'), findsOneWidget);

        // Kembali -> pop dengan animasi balik simetris
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(find.byType(SlideTransition), findsWidgets);
        await tester.pumpAndSettle();
        expect(find.text('Buka Kedua'), findsOneWidget);
      },
    );

    testWidgets(
      'SystemSettingsPage renders SwitchListTile inside Material and validates phone/email',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());

        final mockHttp = MockClient((req) async {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'company_name': 'CV Arthamas Graha',
                'address': 'Jl. Merpati No. 1',
                'phone': '08123456789',
                'email': 'info@arthamas.test',
                'site_survey_photo_required': true,
                'can_edit_settings': true,
              },
            }),
            200,
          );
        });

        AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-settings'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );

        await tester.pumpWidget(const MaterialApp(home: SystemSettingsPage()));
        await tester.pumpAndSettle();
        if (find.text('Lewati').evaluate().isNotEmpty) {
          await tester.tap(find.text('Lewati'));
          await tester.pumpAndSettle();
        }

        expect(find.text('Pengaturan'), findsOneWidget);
        expect(find.byType(SwitchListTile), findsNothing);
        expect(tester.takeException(), isNull);

        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(3), '   ');
        await tester.enterText(fields.at(4), 'bukan-email');

        await tester.tap(find.byKey(const Key('settings_save_button')));
        await tester.pumpAndSettle();

        expect(find.text('Telepon wajib diisi'), findsOneWidget);
        expect(find.text('Format email tidak valid'), findsOneWidget);
        await tester.drag(find.byType(ListView), const Offset(0, -450));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('settings_letterhead_preview_card')),
          findsOneWidget,
        );

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'EquipmentsPage status sheet keeps synthetic project when currentProjectId is missing from active list',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/equipments/rentals')) {
            return http.Response(
              jsonEncode({'success': true, 'data': []}),
              200,
            );
          }
          if (req.url.path.endsWith('/equipments')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 9,
                    'code': 'EQ-09',
                    'name': 'Excavator Mini',
                    'status': 'dipinjam',
                    'condition': 'Baik',
                    'daily_cost': 1500000,
                    'current_project_id': 77,
                    'project': {
                      'id': 77,
                      'project_code': 'PRJ-77',
                      'name': 'Proyek Arsip Lama',
                    },
                  },
                ],
                'meta': {'stats': {}},
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/projects')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 10,
                    'project_code': 'PRJ-10',
                    'name': 'Proyek Aktif Baru',
                    'location': 'Jakarta',
                    'client_name': 'PT Baru',
                    'progress': 25,
                    'status': 'berjalan',
                    'manager': 'Budi',
                  },
                ],
                'meta': {'stats': {}},
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-eq'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 1,
          name: 'Owner',
          username: 'owner',
          role: 'owner',
          roleLabel: 'Owner',
          isOwner: true,
          token: 'tok-eq',
          permissions: ['equipments.view', 'equipments.edit'],
        );

        await tester.pumpWidget(const MaterialApp(home: EquipmentsPage()));
        await tester.pumpAndSettle();
        if (find.text('Lewati').evaluate().isNotEmpty) {
          await tester.tap(find.text('Lewati'));
          await tester.pumpAndSettle();
        }

        await tester.ensureVisible(find.text('Kembalikan'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kembalikan'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.textContaining('Proyek Arsip Lama'), findsWidgets);

        Navigator.of(tester.element(find.text('Perbarui Status'))).pop();
        await tester.pumpAndSettle();

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'ProgressReportPage dropdown updates cleanly when selected project reaches 100% and leaves active list',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        var project1Finished = false;

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('.png')) {
            return http.Response.bytes(const [
              0x89,
              0x50,
              0x4E,
              0x47,
              0x0D,
              0x0A,
              0x1A,
              0x0A,
              0x00,
              0x00,
              0x00,
              0x0D,
              0x49,
              0x48,
              0x44,
              0x52,
              0x00,
              0x00,
              0x00,
              0x01,
              0x00,
              0x00,
              0x00,
              0x01,
              0x08,
              0x06,
              0x00,
              0x00,
              0x00,
              0x1F,
              0x15,
              0xC4,
              0x89,
              0x00,
              0x00,
              0x00,
              0x0A,
              0x49,
              0x44,
              0x41,
              0x54,
              0x78,
              0x9C,
              0x63,
              0x00,
              0x01,
              0x00,
              0x00,
              0x05,
              0x00,
              0x01,
              0x0D,
              0x0A,
              0x2D,
              0xB4,
              0x00,
              0x00,
              0x00,
              0x00,
              0x49,
              0x45,
              0x4E,
              0x44,
              0xAE,
              0x42,
              0x60,
              0x82,
            ], 200);
          }
          if (req.method == 'POST' && req.url.path.contains('/progress')) {
            project1Finished = true;
            return http.Response(
              jsonEncode({'success': true, 'message': 'Progres tercatat'}),
              200,
            );
          }
          if (req.url.path.endsWith('/projects')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 1,
                    'project_code': 'PRJ-01',
                    'name': 'Proyek Finishing',
                    'location': 'Bandung',
                    'client_name': 'Klien 1',
                    'progress': project1Finished ? 100 : 99,
                    'status': project1Finished ? 'selesai' : 'berjalan',
                    'manager': 'Andi',
                  },
                  {
                    'id': 2,
                    'project_code': 'PRJ-02',
                    'name': 'Proyek Lanjutan',
                    'location': 'Surabaya',
                    'client_name': 'Klien 2',
                    'progress': 30,
                    'status': 'berjalan',
                    'manager': 'Siti',
                  },
                ],
                'meta': {'stats': {}},
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 1,
                  'project_id': 1,
                  'target': 'Proyek Finishing',
                  'old_pct': 80,
                  'new_pct': 90,
                  'user': 'Andi',
                  'notes': 'Pengecoran selesai',
                  'time_ago': 'Baru saja',
                  'photos': [
                    '/api/v1/media/progress1.png',
                    '/api/v1/media/progress2.png',
                  ],
                },
              ],
            }),
            200,
          );
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-prog'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 2,
          name: 'Pengawas',
          username: 'pengawas',
          role: 'pengawas',
          roleLabel: 'Pengawas',
          isOwner: false,
          token: 'tok-prog',
          permissions: ['progress.view', 'progress.create'],
        );

        await tester.pumpWidget(
          MaterialApp(
            home: const ProgressReportPage(),
            routes: {
              ProgressHistoryPage.routeName: (_) => const ProgressHistoryPage(),
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('progress_back_button')), findsOneWidget);
        expect(
          find.byKey(const Key('progress_history_button')),
          findsOneWidget,
        );
        expect(find.text('PROGRES LAPANGAN'), findsNothing);
        expect(find.text('Laporan Progres'), findsOneWidget);
        expect(find.text('Bisa Offline'), findsNothing);
        expect(find.byType(BackdropFilter), findsNothing);

        // Klik gambar riwayat progres -> muncul pop-up zoomable yang tidak menutupi seluruh layar
        final outerScrollable = find.byType(Scrollable).first;
        final photoThumb = find.byKey(const Key('progress_photo_1_0'));
        await tester.scrollUntilVisible(
          photoThumb,
          240,
          scrollable: outerScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(photoThumb);
        await tester.pumpAndSettle();

        final viewerFinder = find.byKey(
          const Key('photo_preview_interactive_viewer'),
        );
        expect(viewerFinder, findsOneWidget);
        final cardSize = tester.getSize(
          find.byKey(const Key('photo_preview_card')),
        );
        final screenHeight =
            tester.view.physicalSize.height / tester.view.devicePixelRatio;
        expect(cardSize.height, lessThan(screenHeight));

        expect(find.text('100%'), findsOneWidget);
        await tester.tap(find.byKey(const Key('photo_zoom_in_button')));
        await tester.pumpAndSettle();
        expect(find.text('160%'), findsOneWidget);

        await tester.tap(find.byKey(const Key('photo_zoom_out_button')));
        await tester.pumpAndSettle();
        expect(find.text('100%'), findsOneWidget);

        await tester.tap(find.byKey(const Key('photo_preview_close_button')));
        await tester.pumpAndSettle();
        expect(viewerFinder, findsNothing);

        final prj1Finder = find.textContaining('PRJ-01 — Proyek Finishing');
        await tester.scrollUntilVisible(
          prj1Finder.first,
          -240,
          scrollable: outerScrollable,
        );
        await tester.pumpAndSettle();
        expect(prj1Finder, findsWidgets);

        await tester.enterText(
          find.byType(TextField).first,
          'Selesai serah terima 100%',
        );
        await tester.scrollUntilVisible(
          find.text('Kirim Laporan Progres'),
          150,
          scrollable: outerScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kirim Laporan Progres'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.textContaining('PRJ-02 — Proyek Lanjutan'), findsWidgets);

        await tester.tap(find.byKey(const Key('progress_history_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('progress_history_back_button')),
          findsOneWidget,
        );
        expect(find.text('Riwayat Progres Proyek'), findsOneWidget);

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'ServerSettingsDialog handles early close during connection test without controller-after-dispose error',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        await AppConfig.init();

        final db = AppDatabase(NativeDatabase.memory());
        final pingCompleter = Completer<http.Response>();

        AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-srv'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: MockClient((_) => pingCompleter.future),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => ServerSettingsDialog.show(context),
                    child: const Text('Buka Server'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Buka Server'));
        await tester.pumpAndSettle();
        expect(find.text('Uji Koneksi'), findsOneWidget);

        await tester.tap(find.text('Uji Koneksi'));
        await tester.pump();

        // Tutup bottom sheet sebelum response async tiba
        Navigator.of(tester.element(find.text('Uji Koneksi'))).pop();
        await tester.pumpAndSettle();

        pingCompleter.complete(
          http.Response(jsonEncode({'status': 'ok'}), 200),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'ProjectsPage edit flow uses glassmorphism sheet, modern selector, HH/BB/TTTT digits-only dates & Rupiah dots',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        Map<String, dynamic>? updatedPayload;
        var deletedId = 0;

        final mockHttp = MockClient((req) async {
          if (req.method == 'DELETE' && req.url.path.endsWith('/projects/5')) {
            deletedId = 5;
            return http.Response(
              jsonEncode({'success': true, 'message': 'Proyek diarsipkan'}),
              200,
            );
          }
          if (req.method == 'PUT' && req.url.path.endsWith('/projects/5')) {
            updatedPayload = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 5,
                  'project_code': 'PRJ-005',
                  'name': updatedPayload!['name'],
                  'location': updatedPayload!['location'],
                  'manager': updatedPayload!['manager'],
                  'client_id': 3,
                  'client_name': 'PT Konstruksi Maju',
                  'contract_value': updatedPayload!['contract_value'],
                  'budget': updatedPayload!['budget'],
                  'spent': 50000000,
                  'remaining_budget':
                      (updatedPayload!['budget'] as num) - 50000000,
                  'progress': 45,
                  'status': updatedPayload!['status'],
                  'status_label': 'Selesai',
                  'start_date': updatedPayload!['start_date'],
                  'end_date': updatedPayload!['end_date'],
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/projects/5')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 5,
                  'project_code': 'PRJ-005',
                  'name': 'Gedung Perkotaan',
                  'materials': [],
                  'equipment': [],
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/clients')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 3,
                    'name': 'PT Konstruksi Maju',
                    'email': 'cs@km.test',
                    'phone': '628111111111',
                    'address': 'Jakarta',
                    'category': 'Swasta',
                  },
                ],
                'meta': {
                  'categories': ['Swasta'],
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/projects')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 5,
                    'project_code': 'PRJ-005',
                    'name': 'Gedung Perkotaan',
                    'location': 'Jakarta Selatan',
                    'manager': 'Budi Santoso',
                    'client_id': 3,
                    'client_name': 'PT Konstruksi Maju',
                    'contract_value': 300000000,
                    'budget': 250000000,
                    'spent': 50000000,
                    'remaining_budget': 200000000,
                    'progress': 45,
                    'status': 'aktif',
                    'status_label': 'Aktif',
                    'start_date': '2026-01-15',
                    'end_date': '2026-07-15',
                  },
                ],
                'meta': {'stats': {}},
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-proj'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 1,
          name: 'Owner',
          username: 'owner',
          role: 'owner',
          roleLabel: 'Owner',
          isOwner: true,
          token: 'tok-proj',
          permissions: [
            'projects.view',
            'projects.create',
            'projects.edit',
            'projects.delete',
            'finance.view',
          ],
        );

        await tester.pumpWidget(const MaterialApp(home: ProjectsPage()));
        await tester.pumpAndSettle();

        // Verifikasi header bersih, tombol back & tombol + baru tanpa blur/backdrop dekoratif
        expect(find.byKey(const Key('projects_back_button')), findsOneWidget);
        expect(find.byKey(const Key('projects_create_button')), findsOneWidget);
        expect(find.text('PORTFOLIO PROYEK'), findsNothing);
        expect(find.text('Daftar Proyek'), findsOneWidget);
        expect(find.byType(BackdropFilter), findsNothing);

        // Akses Edit Proyek lewat Detail Sheet
        await tester.tap(find.text('Gedung Perkotaan'));
        await tester.pumpAndSettle();
        expect(find.byType(BackdropFilter), findsNothing);
        await tester.tap(find.byKey(const Key('project_detail_edit_button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('project_form_submit_button')),
          findsOneWidget,
        );
        expect(find.text('Edit Proyek'), findsWidgets);
        expect(find.byType(BackdropFilter), findsNothing);
        expect(find.text('300.000.000'), findsOneWidget);
        expect(find.text('250.000.000'), findsOneWidget);
        expect(find.text('15/01/2026'), findsOneWidget);
        expect(find.text('15/07/2026'), findsOneWidget);

        // Input angka di RAB -> otomatis bertitik per 3 digit
        final budgetField = find.byKey(const Key('project_budget_field'));
        await tester.ensureVisible(budgetField);
        await tester.enterText(budgetField, '1500000000');
        await tester.pumpAndSettle();
        expect(find.text('1.500.000.000'), findsOneWidget);

        // Input tanggal HH/BB/TTTT -> blokir non-digit & autoformat
        final startDateField = find.byKey(
          const Key('project_start_date_field'),
        );
        await tester.ensureVisible(startDateField);
        await tester.enterText(startDateField, '01abc02def2026');
        await tester.pumpAndSettle();
        expect(find.text('01/02/2026'), findsOneWidget);

        final endDateField = find.byKey(const Key('project_end_date_field'));
        await tester.ensureVisible(endDateField);
        await tester.enterText(endDateField, '28112026');
        await tester.pumpAndSettle();
        expect(find.text('28/11/2026'), findsOneWidget);

        // Dropdown modern status proyek -> tutup tidak mengubah nilai, pilih Selesai mengubah status
        final statusDropdown = find.byKey(const Key('project_status_dropdown'));
        await tester.ensureVisible(statusDropdown);
        await tester.tap(statusDropdown);
        await tester.pumpAndSettle();
        expect(find.text('Ubah Status Proyek'), findsOneWidget);
        await tester.tap(find.text('Selesai').last);
        await tester.pumpAndSettle();

        // Simpan perubahan -> konfirmasi dialog Selesai -> pastikan payload mengirim integer + YYYY-MM-DD ke API
        await tester.tap(find.byKey(const Key('project_form_submit_button')));
        await tester.pumpAndSettle();
        expect(find.text('Selesaikan Proyek?'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('project_confirm_complete_button')),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(updatedPayload, isNotNull);
        expect(updatedPayload!['budget'], 1500000000);
        expect(updatedPayload!['contract_value'], 300000000);
        expect(updatedPayload!['start_date'], '2026-02-01');
        expect(updatedPayload!['end_date'], '2026-11-28');
        expect(updatedPayload!['status'], 'selesai');

        // Verifikasi pop-up modern dan sederhana saat klik Arsipkan melalui Detail Sheet
        await tester.tap(find.text('Gedung Perkotaan'));
        await tester.pumpAndSettle();
        final archiveBtn = find.text('Arsipkan');
        await tester.ensureVisible(archiveBtn);
        await tester.tap(archiveBtn);
        await tester.pumpAndSettle();
        expect(find.text('Arsipkan Proyek?'), findsOneWidget);
        expect(find.text('PRJ-005 · Gedung Perkotaan'), findsOneWidget);
        await tester.tap(find.byKey(const Key('archive_confirm_button')));
        await tester.pumpAndSettle();
        expect(deletedId, 5);

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'SurveysPage modern header, survey photo opens compact zoomable preview',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('.png')) {
            return http.Response.bytes(const [
              0x89,
              0x50,
              0x4E,
              0x47,
              0x0D,
              0x0A,
              0x1A,
              0x0A,
              0x00,
              0x00,
              0x00,
              0x0D,
              0x49,
              0x48,
              0x44,
              0x52,
              0x00,
              0x00,
              0x00,
              0x01,
              0x00,
              0x00,
              0x00,
              0x01,
              0x08,
              0x06,
              0x00,
              0x00,
              0x00,
              0x1F,
              0x15,
              0xC4,
              0x89,
              0x00,
              0x00,
              0x00,
              0x0A,
              0x49,
              0x44,
              0x41,
              0x54,
              0x78,
              0x9C,
              0x63,
              0x00,
              0x01,
              0x00,
              0x00,
              0x05,
              0x00,
              0x01,
              0x0D,
              0x0A,
              0x2D,
              0xB4,
              0x00,
              0x00,
              0x00,
              0x00,
              0x49,
              0x45,
              0x4E,
              0x44,
              0xAE,
              0x42,
              0x60,
              0x82,
            ], 200);
          }
          if (req.url.path.endsWith('/projects')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 1,
                    'project_code': 'PRJ-01',
                    'name': 'Lahan Cikarang',
                    'location': 'Bekasi',
                    'client_name': 'Klien',
                    'progress': 10,
                    'status': 'berjalan',
                    'manager': 'Andi',
                  },
                ],
                'meta': {'stats': {}},
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 7,
                  'project_id': 1,
                  'project': {'name': 'Lahan Cikarang'},
                  'surveyor': {'name': 'Budi'},
                  'status': 'approved',
                  'soil_type': 'Tanah Liat',
                  'contour': 'Datar',
                  'documents': [
                    {
                      'file_name': 'lokasi1.png',
                      'file_type': 'photo',
                      'file_url': '/api/v1/media/lokasi1.png',
                    },
                    {
                      'file_name': 'lokasi2.png',
                      'file_type': 'photo',
                      'file_url': '/api/v1/media/lokasi2.png',
                    },
                  ],
                },
              ],
              'meta': {'photo_required': false},
            }),
            200,
          );
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-survey'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 3,
          name: 'Surveyor',
          username: 'surveyor',
          role: 'surveyor',
          roleLabel: 'Surveyor',
          isOwner: false,
          token: 'tok-survey',
          permissions: ['site-surveys.view', 'site-surveys.create'],
        );

        await tester.pumpWidget(const MaterialApp(home: SurveysPage()));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('surveys_back_button')), findsOneWidget);
        expect(find.byKey(const Key('surveys_create_button')), findsNothing);
        expect(find.text('Survei Lokasi'), findsOneWidget);
        expect(find.text('LAPANGAN'), findsNothing);
        expect(find.text('Draft'), findsNothing);
        expect(find.text('Lahan Cikarang'), findsOneWidget);

        // Latar polos bersih (#FFFFFF) & kartu hasil survei ber-border #E2E8F0
        expect(find.byType(BackdropFilter), findsNothing);
        final surveyCardContainer = tester.widget<Container>(
          find.byKey(const Key('survey_card_7')),
        );
        final surveyCardDeco = surveyCardContainer.decoration! as BoxDecoration;
        expect(surveyCardDeco.color, Colors.white);

        final thumb = find.byKey(const Key('survey_photo_7_1'));
        await tester.scrollUntilVisible(
          thumb,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(thumb);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('photo_preview_interactive_viewer')),
          findsOneWidget,
        );
        expect(find.text('Foto 2 dari 2'), findsOneWidget);
        final cardSize = tester.getSize(
          find.byKey(const Key('photo_preview_card')),
        );
        expect(
          cardSize.height,
          lessThan(
            tester.view.physicalSize.height / tester.view.devicePixelRatio,
          ),
        );
        await tester.tap(find.byKey(const Key('photo_zoom_in_button')));
        await tester.pumpAndSettle();
        expect(find.text('160%'), findsOneWidget);
        await tester.tap(find.byKey(const Key('photo_preview_close_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('photo_preview_interactive_viewer')),
          findsNothing,
        );

        // Form input survei hanya tersedia untuk Owner/Admin sistem -> ganti ke Owner
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 1,
          name: 'Pemilik Perusahaan',
          username: 'owner',
          role: 'owner',
          roleLabel: 'Pemilik Perusahaan',
          isOwner: true,
          token: 'tok-owner',
          permissions: ['site-surveys.view', 'site-surveys.create'],
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pumpWidget(const MaterialApp(home: SurveysPage()));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('surveys_create_button')), findsOneWidget);

        // Form input survei: tanpa teks "(Bisa Offline)", jenis tanah & kontur berupa dropdown
        await tester.tap(find.byKey(const Key('surveys_create_button')));
        await tester.pumpAndSettle();
        expect(find.text('Input Survei Lokasi'), findsOneWidget);
        expect(find.textContaining('Bisa Offline'), findsNothing);
        expect(find.byKey(const Key('survey_soil_dropdown')), findsOneWidget);
        expect(
          find.byKey(const Key('survey_contour_dropdown')),
          findsOneWidget,
        );
        await tester.ensureVisible(
          find.byKey(const Key('survey_contour_dropdown')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('survey_contour_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Berbukit').last);
        await tester.pumpAndSettle();
        expect(find.text('Berbukit'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const Key('survey_sheet_close_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('survey_sheet_close_button')));
        await tester.pumpAndSettle();
        expect(find.text('Input Survei Lokasi'), findsNothing);

        await _disposeTestServices(tester);
      },
    );
    testWidgets(
      'SurveyApprovalsPage uses same modern UI and opens modern reject dialog',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        var surveyStatus = 'pending';
        var startReviewCalled = false;
        var approvedCalled = false;
        final requestedStatuses = <String>[];
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/review') && req.method == 'POST') {
            final decoded = jsonDecode(req.body) as Map<String, dynamic>;
            if (decoded['action'] == 'start_review') {
              startReviewCalled = true;
              surveyStatus = 'review';
            } else if (decoded['action'] == 'approve') {
              approvedCalled = true;
              surveyStatus = 'approved';
            }
            return http.Response(
              jsonEncode({'success': true, 'message': 'Status diperbarui'}),
              200,
            );
          }
          if (req.url.path.contains('/site-surveys')) {
            requestedStatuses.add(req.url.queryParameters['status'] ?? '');
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 9,
                  'project_id': 1,
                  'project': {'name': 'Lahan Bogor'},
                  'surveyor': {'name': 'Rina'},
                  'status': surveyStatus,
                  'area_size': 1500,
                  'elevation': 0,
                  'soil_type': 'Tanah Berpasir',
                  'contour': 'Landai',
                  'accessibility': 'Kontur rata, truk material dapat masuk.',
                  'documents': [],
                },
              ],
              'meta': {},
            }),
            200,
          );
        });
        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-appr'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 4,
          name: 'Manajer',
          username: 'manajer',
          role: 'manajer',
          roleLabel: 'Manajer',
          isOwner: true,
          token: 'tok-appr',
          permissions: ['site-surveys.view', 'site-surveys.approve'],
        );

        await tester.pumpWidget(const MaterialApp(home: SurveyApprovalsPage()));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('survey_approvals_back_button')),
          findsOneWidget,
        );
        expect(find.text('Validasi Survei'), findsOneWidget);
        expect(find.text('PERSETUJUAN'), findsNothing);
        expect(requestedStatuses.first, 'all');
        expect(
          find.byKey(const Key('approvals_monitor_strip')),
          findsNothing,
        );
        expect(find.text('Semua'), findsOneWidget);
        expect(find.text('Lahan Bogor'), findsOneWidget);
        expect(find.text('Tolak'), findsOneWidget);
        expect(find.text('Mulai Tinjau'), findsOneWidget);
        expect(find.text('Terima'), findsNothing);
        expect(find.text('Luas Lahan'), findsOneWidget);
        expect(find.text('1.500 m²'), findsOneWidget);
        expect(find.text('Elevasi'), findsOneWidget);
        expect(find.text('0 mdpl'), findsOneWidget);
        expect(
          find.text('Keterangan: Kontur rata, truk material dapat masuk.'),
          findsOneWidget,
        );
        expect(find.textContaining('Akses:'), findsNothing);

        // Latar validasi bersih (#FFFFFF) tanpa backdrop dekoratif, panel filter putih bersih
        expect(find.byType(BackdropFilter), findsNothing);
        final filterBox = tester.widget<ColoredBox>(
          find
              .descendant(
                of: find.byType(SurveyFilterPanel),
                matching: find.byType(ColoredBox),
              )
              .first,
        );
        expect(filterBox.color, Colors.white);
        await tester.tap(find.text('Tolak'));
        await tester.pumpAndSettle();
        expect(find.text('Catatan Revisi Survei'), findsOneWidget);
        expect(
          find.byKey(const Key('survey_reject_notes_field')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('survey_reject_reason_0')));
        await tester.pumpAndSettle();
        final rejectField = tester.widget<TextField>(
          find.byKey(const Key('survey_reject_notes_field')),
        );
        expect(rejectField.controller?.text, 'Foto kurang jelas');
        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
        expect(find.text('Catatan Revisi Survei'), findsNothing);

        // Mulai Tinjau terlebih dahulu -> ubah status ke review agar tombol Terima muncul
        await tester.tap(find.text('Mulai Tinjau'));
        await tester.pumpAndSettle();
        expect(startReviewCalled, isTrue);
        expect(find.text('Terima'), findsOneWidget);

        // Konfirmasi Terima -> memanggil API approve
        await tester.tap(find.text('Terima'));
        await tester.pumpAndSettle();
        expect(find.text('Terima Survei Ini?'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('survey_approve_confirm_button')),
        );
        await tester.pumpAndSettle();
        expect(approvedCalled, isTrue);

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'ClientsPage renders modern header, themed backdrop, solid cards, detail sheet, form & delete popup',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        Map<String, dynamic>? createdPayload;
        int? deletedId;
        final clients = <Map<String, dynamic>>[
          {
            'id': 1,
            'name': 'Hendra Wijaya',
            'company': 'PT Graha Mandiri',
            'category': 'Klien',
            'phone': '628123456789',
            'email': 'hendra@graha.co.id',
            'address': 'Jl. Sudirman No. 12',
            'projects_count': 3,
          },
          {
            'id': 2,
            'name': 'Rudi Santoso',
            'company': 'CV Baja Utama',
            'category': 'Vendor',
            'phone': '628198765432',
            'email': '',
            'address': 'Bandung',
            'projects_count': 1,
          },
        ];

        final mockHttp = MockClient((req) async {
          if (req.method == 'POST' && req.url.path.endsWith('/clients')) {
            createdPayload = jsonDecode(req.body) as Map<String, dynamic>;
            final added = {'id': 3, ...createdPayload!, 'projects_count': 0};
            clients.add(added);
            return http.Response(
              jsonEncode({'success': true, 'data': added}),
              201,
            );
          }
          if (req.method == 'DELETE' && req.url.path.endsWith('/clients/1')) {
            deletedId = 1;
            clients.removeWhere((c) => c['id'] == 1);
            return http.Response(
              jsonEncode({'success': true, 'message': 'Mitra dihapus'}),
              200,
            );
          }
          final catFilter = req.url.queryParameters['category'] ?? '';
          final list = catFilter.isEmpty
              ? clients
              : clients.where((c) => c['category'] == catFilter).toList();
          return http.Response(
            jsonEncode({
              'success': true,
              'data': list,
              'meta': {
                'available_categories': ['Klien', 'Vendor', 'Subkontraktor'],
              },
            }),
            200,
          );
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-client'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 5,
          name: 'Admin',
          username: 'admin',
          role: 'owner',
          roleLabel: 'Owner',
          isOwner: true,
          token: 'tok-client',
          permissions: [
            'clients.view',
            'clients.create',
            'clients.edit',
            'clients.delete',
          ],
        );

        await tester.pumpWidget(const MaterialApp(home: ClientsPage()));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('clients_back_button')), findsOneWidget);
        expect(find.byKey(const Key('clients_create_button')), findsOneWidget);
        expect(find.text('KEMITRAAN'), findsNothing);
        expect(find.text('Klien & Vendor'), findsOneWidget);
        final clientsScaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(clientsScaffold.backgroundColor, Colors.white);
        expect(find.text('Hendra Wijaya'), findsOneWidget);
        expect(find.text('CV Baja Utama'), findsOneWidget);

        // Latar klien bersih (#F8FAFC) tanpa backdrop dekoratif, kartu solid putih
        expect(find.byType(BackdropFilter), findsNothing);
        final filterWidget = tester.widget<SurveyFilterPanel>(
          find.byType(SurveyFilterPanel),
        );
        expect(filterWidget.pillStyle, isTrue);

        // Ketuk kartu untuk melihat Detail Mitra
        await tester.scrollUntilVisible(
          find.byKey(const Key('client_card_1')),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('client_card_1')));
        await tester.pumpAndSettle();
        expect(find.text('Telepon / WhatsApp'), findsOneWidget);
        expect(find.text('Proyek Terkait'), findsOneWidget);
        expect(find.text('Edit Mitra'), findsOneWidget);
        expect(find.text('Jl. Sudirman No. 12'), findsWidgets);
        await tester.tap(find.byIcon(Icons.close_rounded).last);
        await tester.pumpAndSettle();

        // Buka sheet Tambah Klien / Vendor & simpan Vendor baru
        await tester.tap(find.byKey(const Key('clients_create_button')));
        await tester.pumpAndSettle();
        expect(find.text('Tambah Klien'), findsOneWidget);
        await tester.tap(find.byKey(const Key('client_category_chip_Vendor')));
        await tester.pumpAndSettle();
        expect(find.text('Tambah Vendor'), findsOneWidget);
        expect(find.text('Simpan Vendor'), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('client_name_field')),
          'Sari Dewi',
        );
        await tester.enterText(
          find.byKey(const Key('client_company_field')),
          'PT Material Abadi',
        );
        await tester.enterText(
          find.byKey(const Key('client_phone_field')),
          '628111222333',
        );
        final submitBtn = find.byKey(const Key('client_form_submit_button'));
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();
        expect(createdPayload?['name'], 'Sari Dewi');
        expect(createdPayload?['category'], 'Vendor');
        expect(find.text('Sari Dewi'), findsOneWidget);

        // Verifikasi pop-up Hapus Mitra modern (dibuka lewat Detail Mitra)
        await tester.scrollUntilVisible(
          find.byKey(const Key('client_card_1')),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('client_card_1')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hapus'));
        await tester.pumpAndSettle();
        expect(find.text('Hapus Mitra?'), findsOneWidget);
        expect(find.text('Hendra Wijaya · Klien'), findsOneWidget);
        await tester.tap(find.byKey(const Key('client_delete_confirm_button')));
        await tester.pumpAndSettle();
        expect(deletedId, 1);

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'Logout navigates to fullscreen centered Welcome screen without sideways offset or narrow layout',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase(NativeDatabase.memory());
        final mockHttp = MockClient((req) async {
          return http.Response(jsonEncode({'success': true}), 200);
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-logout'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 9,
          name: 'Andi Pratama',
          username: 'andi',
          role: 'owner',
          roleLabel: 'Owner',
          isOwner: true,
          token: 'tok-logout',
          permissions: ['dashboard.view'],
        );

        await tester.pumpWidget(
          const SimproApp(initialRoute: ProfilePage.routeName),
        );
        await tester.pumpAndSettle();

        final logoutBtn = find.byKey(
          const Key('profile_logout_button'),
          skipOffstage: false,
        );
        await tester.scrollUntilVisible(
          logoutBtn,
          260,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(logoutBtn);
        await tester.pumpAndSettle();

        expect(find.text('Konfirmasi Keluar'), findsOneWidget);
        await tester.tap(find.text('Keluar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        // Saat transisi logout maupun setelah masuk Welcome Screen, harus full 1 layar & tidak menyamping
        final welcomeFinder = find.byKey(const Key('welcome_stage'));
        expect(welcomeFinder, findsOneWidget);
        final rectMid = tester.getRect(welcomeFinder);
        expect(rectMid.left, closeTo(0.0, 0.5));
        expect(rectMid.width, closeTo(390.0, 0.5));

        await tester.pump(const Duration(milliseconds: 500));
        final rectSettled = tester.getRect(welcomeFinder);
        expect(rectSettled.left, closeTo(0.0, 0.5));
        expect(rectSettled.width, closeTo(390.0, 0.5));
        expect(rectSettled.height, closeTo(844.0, 0.5));

        final simproRect = tester.getRect(find.text('SIMPRO'));
        expect((simproRect.center.dx - 195.0).abs(), lessThan(2.0));

        // Lanjut ke form Login setelah timer Welcome selesai
        await tester.pump(const Duration(milliseconds: 2200));
        await tester.pump(const Duration(milliseconds: 700));
        expect(find.text('CV. Arthamas Graha Login'), findsOneWidget);

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'Role parity: Owner sees all 16 Web modules & Monitoring Ringkas shows Validasi Material/Stok Gudang, while Admin/Pengawas/Logistik are scoped strictly',
      (WidgetTester tester) async {
        const owner = Authentication(
          id: 1,
          name: 'Owner Sistem',
          username: 'owner',
          role: 'owner',
          isOwner: true,
          token: 'tok-owner',
        );
        const admin = Authentication(
          id: 2,
          name: 'Admin Sistem',
          username: 'admin',
          role: 'admin',
          isOwner: false,
          token: 'tok-admin',
          permissions: [
            AppPermissions.dashboardView,
            AppPermissions.clientsView,
            AppPermissions.projectsView,
            AppPermissions.progressView,
            AppPermissions.materialsView,
            AppPermissions.materialRequestsView,
            AppPermissions.equipmentsView,
            AppPermissions.financeView,
            AppPermissions.documentsView,
            AppPermissions.reportsView,
            AppPermissions.reportsExport,
            AppPermissions.usersView,
            AppPermissions.siteSurveysView,
            AppPermissions.siteSurveysCreate,
            AppPermissions.siteSurveysApprove,
            AppPermissions.settingsView,
            AppPermissions.settingsBackupDatabase,
          ],
        );
        const pengawas = Authentication(
          id: 3,
          name: 'Pengawas Lapangan',
          username: 'pengawas',
          role: 'pengawas',
          isOwner: false,
          token: 'tok-pengawas',
          permissions: [
            AppPermissions.dashboardView,
            AppPermissions.projectsView,
            AppPermissions.progressView,
            AppPermissions.siteSurveysView,
            AppPermissions.siteSurveysCreate,
            AppPermissions.siteSurveysEdit,
            AppPermissions.siteSurveysApprove,
            AppPermissions.materialRequestsView,
            AppPermissions.documentsView,
            AppPermissions.reportsView,
          ],
        );

        final ownerRoutes = collectAccessiblePages(
          owner,
        ).map((e) => e.route).toSet();
        expect(ownerRoutes.length, 18);
        expect(ownerRoutes, contains(SurveySubmissionPage.routeName));
        expect(ownerRoutes, contains(MaterialRequestsPage.approvalsRouteName));
        expect(ownerRoutes, contains(MaterialsPage.projectItemsRouteName));
        expect(ownerRoutes, contains(MaterialsPage.routeName));
        expect(ownerRoutes, contains(SystemSettingsPage.routeName));
        expect(ownerRoutes, contains(DatabaseBackupPage.routeName));
        expect(ownerRoutes, contains(ReportsExportPage.routeName));

        final adminRoutes = collectAccessiblePages(
          admin,
        ).map((e) => e.route).toSet();
        expect(adminRoutes, contains(SurveySubmissionPage.routeName));
        expect(adminRoutes, contains(SystemSettingsPage.routeName));
        expect(adminRoutes, contains(DatabaseBackupPage.routeName));
        expect(adminRoutes, contains(UsersManagementPage.routeName));
        expect(
          adminRoutes,
          isNot(contains(MaterialRequestsPage.approvalsRouteName)),
        );

        final pengawasRoutes = collectAccessiblePages(
          pengawas,
        ).map((e) => e.route).toSet();
        expect(pengawasRoutes, contains(SurveySubmissionPage.routeName));
        expect(pengawasRoutes, contains(ReportsExportPage.routeName));
        expect(pengawasRoutes, contains(SurveyApprovalsPage.routeName));
        expect(pengawasRoutes, isNot(contains(MaterialsPage.routeName)));
        expect(
          pengawasRoutes,
          isNot(contains(MaterialRequestsPage.approvalsRouteName)),
        );
        expect(pengawasRoutes, isNot(contains(SystemSettingsPage.routeName)));

        const fullOwnerSummary = DashboardSummary(
          activeProjects: 5,
          finishedProjects: 2,
          totalProjects: 7,
          totalBudgetValue: 900000000,
          totalSpentValue: 400000000,
          totalRemainingBudgetValue: 500000000,
          totalRab: 'Rp 900.000.000',
          realisasiBiaya: 'Rp 400.000.000',
          sisaAnggaran: 'Rp 500.000.000',
          realisasiPercent: 44.4,
          budgetStatus: 'Aman',
          projectProgress: [],
          expenseCategories: [],
          capabilities: {
            'is_owner': true,
            'can_view_projects': true,
            'can_view_finance': true,
            'can_view_materials': true,
            'can_view_material_requests': true,
            'can_approve_material_requests': true,
            'can_view_equipments': true,
            'can_view_clients': true,
            'can_view_documents': true,
            'can_approve_surveys': true,
          },
          widgets: {'kpi_cards': true, 'kpi_finance': true},
          operationalStats: DashboardOperationalStats(
            mrPending: 4,
            warehouseTotal: 18,
            warehouseLowStock: 2,
            equipAvailable: 9,
            equipBorrowed: 1,
            clientsTotal: 6,
            documentsTotal: 14,
          ),
        );
        final bloc = DashboardBloc(
          getDashboardUseCase: GetDashboardUseCase(
            _FakeDashboardRepo(result: Right(fullOwnerSummary)),
          ),
        )..add(const DashboardLoadRequested());
        addTearDown(bloc.close);

        await tester.pumpWidget(
          MaterialApp(
            home: DashboardPage(
              dashboardBloc: bloc,
              userOverride: owner,
              currentDateOverride: DateTime(2026, 11, 29),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final insightsFinder = find.byType(DashboardSimpleInsightsSection);
        await tester.scrollUntilVisible(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Persetujuan Material'),
          ),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Persetujuan Material'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Stok Barang Gudang'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: insightsFinder,
            matching: find.text('Total Anggaran Proyek'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Route /materials/proyek opens tab Material Proyek and /material-requests/approvals restricts access to Owner only',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        final mockHttp = MockClient((req) async {
          if (req.url.path.contains('/materials/project-items')) {
            return http.Response(jsonEncode({'data': []}), 200);
          }
          if (req.url.path.contains('/materials/transactions')) {
            return http.Response(jsonEncode({'data': []}), 200);
          }
          if (req.url.path.contains('/materials')) {
            return http.Response(
              jsonEncode({
                'data': [],
                'units': ['Sak'],
                'stats': {},
              }),
              200,
            );
          }
          if (req.url.path.contains('/material-requests')) {
            return http.Response(jsonEncode({'data': []}), 200);
          }
          return http.Response(jsonEncode({'data': {}}), 200);
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-route-check'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );

        services.currentUserNotifier.value = const AuthenticationModel(
          id: 1,
          name: 'Owner Test',
          username: 'owner',
          role: 'owner',
          isOwner: true,
          token: 'tok-route-check',
        );

        await tester.pumpWidget(
          const SimproApp(
            key: ValueKey('materials_proyek'),
            initialRoute: MaterialsPage.projectItemsRouteName,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('project_materials_list')),
          findsOneWidget,
        );
        expect(find.text('Total Nilai Belanja Proyek'), findsOneWidget);
        expect(find.text('Total Pembelian'), findsOneWidget);
        expect(find.text('Proyek Penerima'), findsOneWidget);
        expect(find.byType(TabBarView), findsNothing);

        // Non-owner ditolak di /material-approvals
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 2,
          name: 'Admin Biasa',
          username: 'admin',
          role: 'admin',
          isOwner: false,
          token: 'tok-route-check',
          permissions: [AppPermissions.materialRequestsView],
        );

        await tester.pumpWidget(
          const SimproApp(
            key: ValueKey('admin_material_approvals'),
            initialRoute: MaterialRequestsPage.approvalsRouteName,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Akses Ditolak'), findsOneWidget);
        expect(find.text('403 Restricted'), findsOneWidget);

        // Owner diizinkan & langsung fokus Validasi Material (filter Menunggu)
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 1,
          name: 'Owner Test',
          username: 'owner',
          role: 'owner',
          isOwner: true,
          token: 'tok-route-check',
        );

        await tester.pumpWidget(
          const SimproApp(
            key: ValueKey('owner_material_approvals'),
            initialRoute: MaterialRequestsPage.approvalsRouteName,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Validasi Material'), findsOneWidget);
        // Pill filter "Menunggu" aktif (teks putih pada latar primary).
        final pendingTexts = tester
            .widgetList<Text>(find.text('Menunggu'))
            .where((t) => t.style?.color == Colors.white);
        expect(pendingTexts, isNotEmpty);

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'SurveySubmissionPage and SurveysPage integrate POST, GET detail, PUT revise, POST submit, and DELETE APIs with Keterangan label',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        Map<String, dynamic>? createdBody;
        Map<String, dynamic>? updatedBody;
        bool detailFetched = false;
        int? deletedSurveyId;

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/projects') && req.method == 'GET') {
            return http.Response(jsonEncode({'data': []}), 200);
          }
          if (req.url.path.endsWith('/site-surveys') && req.method == 'POST') {
            createdBody = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({'success': true, 'message': 'Survei diajukan'}),
              201,
            );
          }
          if (req.url.path.endsWith('/site-surveys/15') &&
              req.method == 'GET') {
            detailFetched = true;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 15,
                  'user_id': 1,
                  'project_id': 2,
                  'project': {
                    'id': 2,
                    'project_code': 'PRJ-002',
                    'name': 'Ruko Deltamas',
                    'location': 'Bekasi',
                  },
                  'surveyor': {'id': 3, 'name': 'Budi'},
                  'status': 'rejected',
                  'area_size': 350,
                  'elevation': 12,
                  'soil_type': 'Tanah Berpasir',
                  'contour': 'Datar',
                  'accessibility': 'Lahan siap bangun dekat jalan utama',
                  'reviewer_notes': 'Lengkapi keterangan elevasi & foto',
                  'documents': [],
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/site-surveys/15') &&
              req.method == 'PUT') {
            updatedBody = jsonDecode(req.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'success': true,
                'message': 'Revisi survei disimpan',
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/site-surveys/15/submit') &&
              req.method == 'POST') {
            return http.Response(
              jsonEncode({'success': true, 'message': 'Survei diajukan ulang'}),
              200,
            );
          }
          if (req.url.path.endsWith('/site-surveys/15') &&
              req.method == 'DELETE') {
            deletedSurveyId = 15;
            return http.Response(
              jsonEncode({'success': true, 'message': 'Survei dihapus'}),
              200,
            );
          }
          if (req.url.path.endsWith('/site-surveys') && req.method == 'GET') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 15,
                    'user_id': 1,
                    'project_id': 2,
                    'project': {
                      'id': 2,
                      'project_code': 'PRJ-002',
                      'name': 'Ruko Deltamas',
                      'location': 'Bekasi',
                    },
                    'surveyor': {'id': 3, 'name': 'Budi'},
                    'status': 'rejected',
                    'area_size': 350,
                    'elevation': 12,
                    'soil_type': 'Tanah Berpasir',
                    'contour': 'Datar',
                    'accessibility': 'Lahan siap bangun dekat jalan utama',
                    'reviewer_notes': 'Lengkapi keterangan elevasi & foto',
                    'documents': [],
                  },
                ],
                'meta': {'photo_required': false},
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'data': {}}), 200);
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-survey-full'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );

        // User tanpa site-surveys.create ditolak di /survey-submission
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 8,
          name: 'Staf',
          username: 'staf',
          role: 'logistik',
          isOwner: false,
          token: 'tok-survey-full',
          permissions: [AppPermissions.siteSurveysView],
        );

        await tester.pumpWidget(
          const SimproApp(
            key: ValueKey('denied_survey_submission'),
            initialRoute: SurveySubmissionPage.routeName,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Akses Ditolak'), findsOneWidget);
        expect(find.text('403 Restricted'), findsOneWidget);

        // Owner diizinkan mengajukan survei baru lewat /survey-submission
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 1,
          name: 'Owner',
          username: 'owner',
          role: 'owner',
          isOwner: true,
          token: 'tok-survey-full',
          permissions: [
            AppPermissions.siteSurveysView,
            AppPermissions.siteSurveysCreate,
            AppPermissions.siteSurveysEdit,
            AppPermissions.siteSurveysDelete,
          ],
        );

        await tester.pumpWidget(
          const SimproApp(
            key: ValueKey('owner_survey_submission'),
            initialRoute: SurveySubmissionPage.routeName,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pengajuan Survei'), findsOneWidget);
        expect(find.text('LAPANGAN'), findsNothing);
        expect(
          find.byKey(const Key('survey_submission_list_button')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('survey_save_draft_button')), findsNothing);
        expect(
          find.textContaining('Keterangan Hasil Survei', findRichText: true),
          findsOneWidget,
        );
        expect(parseSurveyMetric('1.500'), 1500.0);
        expect(parseSurveyMetric('2.500,5'), 2500.5);
        expect(parseSurveyMetric('0 mdpl'), 0.0);

        await tester.enterText(
          find.byKey(const ValueKey('survey_new_project')),
          'Cluster Kalibata Baru',
        );
        await Scrollable.ensureVisible(
          tester.element(find.byKey(const Key('area_suggest_1000'))),
          alignment: 0.3,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('area_suggest_1000')));
        await tester.pumpAndSettle();

        await Scrollable.ensureVisible(
          tester.element(find.byKey(const Key('elev_suggest_0'))),
          alignment: 0.3,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('elev_suggest_0')));
        await tester.pumpAndSettle();

        await Scrollable.ensureVisible(
          tester.element(find.byKey(const Key('access_suggest_0'))),
          alignment: 0.3,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('access_suggest_0')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('survey_accessibility_field')),
          'Akses jalan utama lebar dan siap dilalui truk pengangkut material proyek lapangan',
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('survey_submit_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('survey_submit_button')));
        await tester.pumpAndSettle();

        expect(createdBody?['new_project_name'], 'Cluster Kalibata Baru');
        expect(createdBody?['area_size'], 1000.0);
        expect(createdBody?['elevation'], 0.0);
        expect(
          createdBody?['accessibility'],
          'Akses jalan utama lebar dan siap dilalui truk pengangkut material proyek lapangan',
        );
        expect(createdBody?['submit_type'], 'draft');
        expect(find.text('Pengajuan Survei Terkirim'), findsOneWidget);
        await tester.tap(find.text('Selesai'));
        await tester.pumpAndSettle();

        // Masuk halaman daftar Survei Lokasi -> tampil "Keterangan:", Detail API, Revisi PUT API, Submit & Delete API
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pumpWidget(const MaterialApp(home: SurveysPage()));
        await tester.pumpAndSettle();

        expect(
          find.text('Keterangan: Lahan siap bangun dekat jalan utama'),
          findsOneWidget,
        );
        expect(find.textContaining('Akses:'), findsNothing);

        // Tap kartu -> buka Detail Sheet (GET /site-surveys/15)
        await tester.tap(find.text('Ruko Deltamas'));
        await tester.pumpAndSettle();
        expect(detailFetched, isTrue);
        expect(find.text('PRJ-002'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.edit_outlined).last);
        await tester.pumpAndSettle();

        // Revisi keterangan lalu Simpan Revisi (PUT /site-surveys/15)
        await tester.enterText(
          find.byKey(const Key('survey_accessibility_field')),
          'Revisi keterangan survei lengkap kondisi jalan akses dan area bangunan proyek siap',
        );
        await tester.ensureVisible(
          find.byKey(const Key('survey_save_draft_button')),
        );
        await tester.tap(find.byKey(const Key('survey_save_draft_button')));
        await tester.pumpAndSettle();

        expect(
          updatedBody?['accessibility'],
          'Revisi keterangan survei lengkap kondisi jalan akses dan area bangunan proyek siap',
        );

        // Tombol Ajukan Review di mobile sudah dihilangkan sesuai feedback klien
        expect(find.byKey(const Key('survey_submit_15')), findsNothing);

        // Hapus survei oleh Owner lewat Detail Sheet (DELETE /site-surveys/15)
        await tester.tap(find.text('Ruko Deltamas'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('survey_delete_15')));
        await tester.pumpAndSettle();
        expect(find.text('Hapus Laporan Survei?'), findsOneWidget);
        await tester.tap(find.text('Hapus').last);
        await tester.pumpAndSettle();
        expect(deletedSurveyId, 15);

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'SurveySubmissionPage shows modern popup instead of red banner when upload returns HTTP 413 / THE POST IS TOO LARGE',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/projects') && req.method == 'GET') {
            return http.Response(jsonEncode({'data': []}), 200);
          }
          if (req.url.path.endsWith('/site-surveys') && req.method == 'POST') {
            return http.Response(
              jsonEncode({'message': 'THE POST IS TOO LARGE'}),
              413,
            );
          }
          if (req.url.path.endsWith('/site-surveys') && req.method == 'GET') {
            return http.Response(
              jsonEncode({'success': true, 'data': [], 'meta': {}}),
              200,
            );
          }
          return http.Response(jsonEncode({'data': {}}), 200);
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-413-check'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 1,
          name: 'Owner',
          username: 'owner',
          role: 'owner',
          isOwner: true,
          token: 'tok-413-check',
          permissions: [
            AppPermissions.siteSurveysView,
            AppPermissions.siteSurveysCreate,
          ],
        );

        await tester.pumpWidget(
          const MaterialApp(home: SurveySubmissionPage()),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('survey_new_project')),
          'Proyek Foto Besar',
        );
        await tester.enterText(
          find.byKey(const Key('survey_accessibility_field')),
          'Kondisi lahan survei siap bangun dengan akses jalan raya utama sangat memadai',
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('survey_submit_button')),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('survey_submit_button')));
        await tester.pumpAndSettle();

        expect(find.text('THE POST IS TOO LARGE'), findsNothing);
        expect(find.byType(SnackBar), findsNothing);
        expect(find.text('Ukuran Gambar Terlalu Besar'), findsOneWidget);
        expect(find.textContaining('20 MB per file'), findsOneWidget);
        expect(
          find.byKey(const Key('image_too_large_ok_button')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('image_too_large_ok_button')));
        await tester.pumpAndSettle();
        expect(find.text('Ukuran Gambar Terlalu Besar'), findsNothing);

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'ProgressReportPage displays 20 MB limit hint, filters >20 MB picks via shared popup, and shows popup on HTTP 413',
      (WidgetTester tester) async {
        expect(kMaxImageUploadBytes, 20 * 1024 * 1024);

        var postAttempts = 0;
        final db = AppDatabase(NativeDatabase.memory());
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/projects') && req.method == 'GET') {
            return http.Response(
              jsonEncode({
                'data': [
                  {
                    'id': 21,
                    'project_code': 'PRJ-21',
                    'name': 'Renovasi Gedung A',
                    'location': 'Semarang',
                    'progress': 25,
                    'status': 'aktif',
                  },
                ],
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/progress') && req.method == 'GET') {
            return http.Response(jsonEncode({'data': []}), 200);
          }
          if (req.url.path.endsWith('/projects/21/progress') &&
              req.method == 'POST') {
            postAttempts++;
            if (postAttempts == 1) {
              return http.Response(
                jsonEncode({'message': 'THE POST IS TOO LARGE'}),
                413,
              );
            }
            return http.Response(
              jsonEncode({
                'success': false,
                'message':
                    'Ukuran unggahan terlalu besar untuk batas server API saat ini (post_max_size: 8M, upload_max_filesize: 2M).',
              }),
              413,
            );
          }
          return http.Response(jsonEncode({'data': {}}), 200);
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-prog-20mb'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 2,
          name: 'Pengawas',
          username: 'pengawas',
          role: 'pengawas',
          isOwner: false,
          token: 'tok-prog-20mb',
          permissions: [
            AppPermissions.progressView,
            AppPermissions.progressCreate,
          ],
        );

        await tester.pumpWidget(const MaterialApp(home: ProgressReportPage()));
        await tester.pumpAndSettle();

        expect(find.textContaining('20 MB per file'), findsOneWidget);

        // Uji filter helper shared: 20 MB pas diterima, 21 MB ditolak + pop-up tampil
        final pageCtx = tester.element(find.byType(ProgressReportPage));
        final file20Mb = XFile.fromData(
          Uint8List(20 * 1024 * 1024),
          path: '/tmp/foto_20mb.jpg',
          name: 'foto_20mb.jpg',
        );
        final file21Mb = XFile.fromData(
          Uint8List(21 * 1024 * 1024),
          path: '/tmp/foto_21mb.jpg',
          name: 'foto_21mb.jpg',
        );
        final acceptedFuture = filterPickedImagesWithinLimit(pageCtx, [
          file20Mb,
          file21Mb,
        ], remainingSlots: 5);
        await tester.pumpAndSettle();

        expect(find.text('Ukuran Gambar Terlalu Besar'), findsOneWidget);
        expect(find.textContaining('foto_21mb.jpg (21.0 MB)'), findsOneWidget);
        await tester.tap(find.byKey(const Key('image_too_large_ok_button')));
        await tester.pumpAndSettle();

        final acceptedFiles = await acceptedFuture;
        expect(acceptedFiles.length, 1);
        expect(acceptedFiles.first.name, 'foto_20mb.jpg');

        // Uji respons HTTP 413 saat kirim laporan progres memunculkan pop-up modern, bukan SnackBar merah
        await tester.enterText(
          find.byKey(const Key('progress_notes_field')),
          'Progress pemasangan atap bajaringan',
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('progress_submit_button')),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('progress_submit_button')));
        await tester.pumpAndSettle();

        expect(find.byType(SnackBar), findsNothing);
        expect(find.text('Ukuran Gambar Terlalu Besar'), findsOneWidget);
        expect(find.text('THE POST IS TOO LARGE'), findsNothing);
        await tester.tap(find.byKey(const Key('image_too_large_ok_button')));
        await tester.pumpAndSettle();

        // Uji respons HTTP 413 dengan diagnostik batas PHP server menampilkan catatan server spesifik
        await tester.tap(find.byKey(const Key('progress_submit_button')));
        await tester.pumpAndSettle();
        expect(find.text('Ukuran Gambar Terlalu Besar'), findsOneWidget);
        expect(find.textContaining('post_max_size: 8M'), findsOneWidget);
        await tester.tap(find.byKey(const Key('image_too_large_ok_button')));
        await tester.pumpAndSettle();

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'FinancePage renders clean white Keuangan screen separated from Invoice, opens detail sheet and quick-reason void dialog',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        final mockHttp = MockClient((req) async {
          if (req.url.path.contains('/finance')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'summary': {
                  'total_budget': 500000000,
                  'total_spent': 125000000,
                  'total_income': 200000000,
                  'total_expense': 125000000,
                },
                'data': [
                  {
                    'id': 42,
                    'project_name': 'Gedung Sentosa',
                    'category': 'Material Besi',
                    'description': 'Pembelian besi beton SNI',
                    'amount': 15000000,
                    'date': '2026-12-09',
                    'type': 'expense',
                    'source': 'manual',
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-finance'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 1,
          name: 'Owner',
          username: 'owner',
          role: 'owner',
          isOwner: true,
          token: 'tok-finance',
          permissions: [
            AppPermissions.financeView,
            AppPermissions.financeCreate,
          ],
        );

        await tester.pumpWidget(const MaterialApp(home: FinancePage()));
        await tester.pumpAndSettle();
        if (find.text('Lewati').evaluate().isNotEmpty) {
          await tester.tap(find.text('Lewati'));
          await tester.pumpAndSettle();
        }

        expect(find.byKey(const Key('finance_back_button')), findsOneWidget);
        expect(find.byKey(const Key('finance_create_button')), findsOneWidget);
        expect(find.byKey(const Key('finance_monitor_strip')), findsOneWidget);
        expect(find.byKey(const Key('finance_privacy_toggle')), findsOneWidget);
        expect(find.text('Keuangan Proyek'), findsOneWidget);
        expect(find.text('Invoice & Dokumen'), findsNothing);
        expect(find.byType(TabBar), findsNothing);
        expect(find.text('Total Pengeluaran'), findsAtLeastNWidgets(1));
        expect(find.byKey(const Key('finance_tab_0')), findsOneWidget);
        expect(find.byKey(const Key('finance_tab_1')), findsOneWidget);
        expect(find.byKey(const Key('finance_tab_2')), findsOneWidget);
        expect(find.byKey(const Key('finance_tab_3')), findsNothing);

        // Toggle privasi menyamarkan nominal
        await tester.tap(find.byKey(const Key('finance_privacy_toggle')));
        await tester.pumpAndSettle();
        expect(find.text('Rp ••••••'), findsAtLeastNWidgets(1));

        // Pindah ke tab Pemasukan
        await tester.tap(find.byKey(const Key('finance_tab_1')));
        await tester.pumpAndSettle();
        expect(find.text('Total Pemasukan'), findsAtLeastNWidgets(1));

        // Pindah ke tab Ringkasan untuk statistik, filter & detail transaksi
        await tester.tap(find.byKey(const Key('finance_tab_0')));
        await tester.pumpAndSettle();
        expect(find.text('Statistik'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const Key('finance_project_filter_button')),
          160,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const Key('finance_project_filter_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('finance_date_preset_month')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('finance_tx_42')),
          160,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Material Besi'), findsOneWidget);

        // Ketuk kartu transaksi untuk buka Detail Sheet
        await tester.tap(find.byKey(const Key('finance_tx_42')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('finance_detail_void_42')), findsOneWidget);
        await tester.tap(find.byKey(const Key('finance_detail_void_42')));
        await tester.pumpAndSettle();

        // Dialog batalkan transaksi dengan chip alasan cepat
        expect(find.text('Batalkan Transaksi?'), findsOneWidget);
        await tester.tap(find.byKey(const Key('finance_void_reason_0')));
        await tester.pumpAndSettle();
        final reasonField = tester.widget<TextFormField>(
          find.byKey(const Key('finance_void_reason_field')),
        );
        expect(reasonField.controller?.text, 'Salah input nominal');
        await tester.tap(find.text('Tutup'));
        await tester.pumpAndSettle();

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'EquipmentsPage renders modern header, KPI strip, segmented tabs, detail sheets, and Rupiah create sheet',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/equipments/rentals')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 31,
                    'equipment_id': 9,
                    'equipment_name': 'Excavator Mini',
                    'equipment_code': 'EQ-09',
                    'project_name': 'Proyek Jembatan',
                    'borrowed_at': '2026-12-01',
                    'returned_at': null,
                    'return_status': 'Dipakai',
                    'days_billed': 4,
                    'daily_cost_snapshot': 1500000,
                    'total_cost': 6000000,
                    'notes': 'Penggalian pondasi utama',
                  },
                ],
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/equipments')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 9,
                    'code': 'EQ-09',
                    'name': 'Excavator Mini',
                    'status': 'tersedia',
                    'condition': 'Baik',
                    'daily_cost': 0,
                    'current_project_id': null,
                  },
                ],
                'meta': {'stats': {}},
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/projects')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 10,
                    'project_code': 'PRJ-10',
                    'name': 'Proyek Aktif Baru',
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-eq-modern'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 1,
          name: 'Owner',
          username: 'owner',
          role: 'owner',
          roleLabel: 'Owner',
          isOwner: true,
          token: 'tok-eq-modern',
          permissions: [
            AppPermissions.equipmentsView,
            AppPermissions.equipmentsCreate,
            AppPermissions.equipmentsEdit,
          ],
        );

        await tester.pumpWidget(const MaterialApp(home: EquipmentsPage()));
        await tester.pumpAndSettle();
        if (find.text('Lewati').evaluate().isNotEmpty) {
          await tester.tap(find.text('Lewati'));
          await tester.pumpAndSettle();
        }

        expect(find.byKey(const Key('equipments_back_button')), findsOneWidget);
        expect(find.text('Alat Berat & Aset'), findsOneWidget);
        expect(find.text('Daftar Alat'), findsOneWidget);
        expect(find.text('Riwayat Sewa'), findsOneWidget);
        expect(find.text('Excavator Mini'), findsOneWidget);
        expect(find.text('Aset Internal'), findsOneWidget);

        // Open Equipment detail sheet and verify Edit Info Alat button
        await tester.tap(find.text('Excavator Mini'));
        await tester.pumpAndSettle();
        expect(find.text('Ubah Status / Lokasi Proyek'), findsOneWidget);
        expect(
          find.byKey(const Key('equipment_detail_edit_info_button')),
          findsOneWidget,
        );
        Navigator.of(
          tester.element(find.text('Ubah Status / Lokasi Proyek')),
        ).pop();
        await tester.pumpAndSettle();

        // Open Kirim ke Proyek and select Dipinjam Proyek -> reveals rate toggle
        await tester.ensureVisible(find.text('Kirim ke Proyek'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kirim ke Proyek'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('equipment_status_rate_toggle')),
          findsNothing,
        );
        await tester.tap(find.text('Dipinjam Proyek'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('equipment_status_rate_toggle')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('equipment_status_rate_toggle')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('equipment_status_rate_field')),
          findsOneWidget,
        );
        Navigator.of(tester.element(find.text('Perbarui Status'))).pop();
        await tester.pumpAndSettle();

        // Switch to Riwayat Sewa tab and open Rental detail sheet
        await tester.tap(find.text('Riwayat Sewa'));
        await tester.pumpAndSettle();
        expect(find.text('Proyek: Proyek Jembatan'), findsOneWidget);
        await tester.tap(find.text('Excavator Mini'));
        await tester.pumpAndSettle();
        expect(find.text('Penggalian pondasi utama'), findsOneWidget);
        Navigator.of(
          tester.element(find.text('Penggalian pondasi utama')),
        ).pop();
        await tester.pumpAndSettle();

        // Open Create Equipment sheet and verify disabled EQ-0010 code & no daily_cost
        await tester.tap(find.text('Alat'));
        await tester.pumpAndSettle();
        expect(find.text('Daftarkan Alat Berat Baru'), findsOneWidget);
        final codeField = tester.widget<TextFormField>(
          find.byKey(const Key('equipment_create_code_field')),
        );
        expect(codeField.enabled, isFalse);
        expect(codeField.initialValue, 'EQ-0010');
        expect(
          find.byKey(const Key('equipment_create_brand_field')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('equipment_create_qty_field')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('equipment_create_cost_field')),
          findsNothing,
        );
        Navigator.of(tester.element(find.text('Simpan Alat'))).pop();
        await tester.pumpAndSettle();

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'MaterialRequestsPage separates Pengajuan vs Validasi actions and handles server 500 gracefully',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        var simulateServerError = false;
        String? lastModeParam;

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/materials/catalog-options')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'projects': [
                    {
                      'id': 10,
                      'project_code': 'PRJ-10',
                      'name': 'Proyek Gedung A',
                    },
                  ],
                  'warehouse_materials': [
                    {
                      'id': 1,
                      'name': 'Semen Tiga Roda',
                      'unit': 'Sak',
                      'stock': 20,
                      'effective_price': 65000,
                    },
                  ],
                  'available_equipments': [
                    {
                      'id': 9,
                      'code': 'ALT-0009',
                      'name': 'Excavator Mini',
                      'daily_cost': 1500000,
                    },
                  ],
                  'known_units': ['Sak', 'Kg', 'Batang', 'Pcs', 'Roll', 'Unit'],
                },
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/material-requests')) {
            lastModeParam = req.url.queryParameters['mode'];
            if (simulateServerError) {
              return http.Response(
                jsonEncode({'message': 'Server Error'}),
                500,
              );
            }
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 51,
                    'project_id': 10,
                    'project': {
                      'id': 10,
                      'project_code': 'PRJ-10',
                      'name': 'Proyek Gedung A',
                    },
                    'material_name': 'Semen Tiga Roda',
                    'material_unit': 'Sak',
                    'quantity': 50,
                    'price_per_unit': 65000,
                    'total_cost': 3250000,
                    'status': 'pending',
                    'status_label': 'Menunggu Persetujuan',
                    'destination_type': 'project',
                    'destination_label': 'Langsung Habis di Proyek',
                    'requester': {'id': 2, 'name': 'Pengawas'},
                    'created_at': '2026-12-09T10:00:00Z',
                  },
                ],
                'meta': {'stats': {}},
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'success': true, 'data': []}), 200);
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-mr'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 1,
          name: 'Owner',
          username: 'owner',
          role: 'owner',
          roleLabel: 'Owner',
          isOwner: true,
          token: 'tok-mr',
          permissions: [
            AppPermissions.materialRequestsView,
            AppPermissions.materialRequestsCreate,
          ],
        );

        // 1. Pengajuan Material (approvalsMode = false): no Tolak / Setujui buttons
        await tester.pumpWidget(
          const MaterialApp(home: MaterialRequestsPage()),
        );
        await tester.pumpAndSettle();
        expect(lastModeParam, isNull);
        expect(find.text('Pengajuan Material'), findsOneWidget);
        expect(find.text('Semen Tiga Roda'), findsOneWidget);
        expect(find.text('Tolak'), findsNothing);
        expect(find.text('Setujui'), findsNothing);

        // Open Create Material Request sheet and verify simplified UX:
        // accordion multi-row, Satuan dropdown + Lainnya, and footer actions
        await tester.tap(
          find.byKey(const Key('material_requests_create_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Buat Pengajuan Material'), findsOneWidget);
        expect(find.text('Rincian Material (1 item)'), findsOneWidget);
        expect(find.text('Bahan / Material'), findsOneWidget);
        expect(find.text('Pinjam Alat'), findsOneWidget);
        expect(find.byKey(const Key('mr_item0_unit_dropdown')), findsOneWidget);
        expect(find.text('Masuk Stok Gudang'), findsOneWidget);
        expect(find.text('Langsung di Proyek'), findsOneWidget);
        expect(find.text('Total Estimasi'), findsOneWidget);
        expect(find.text('Kirim Pengajuan Material'), findsOneWidget);
        expect(find.text('Kirim & Buat Baru'), findsOneWidget);

        // Select "Lainnya (Ketik)" in Satuan dropdown -> reveals custom unit field
        await tester.tap(find.byKey(const Key('mr_item0_unit_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lainnya (Ketik)').last);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('mr_item0_custom_unit_field')),
          findsOneWidget,
        );

        // Add row -> Item #1 collapses into summary card & Item #2 opens
        await tester.tap(find.byKey(const Key('mr_add_row_button')));
        await tester.pumpAndSettle();
        expect(find.text('Rincian Material (2 item)'), findsOneWidget);
        expect(find.byKey(const Key('mr_collapsed_item_0')), findsOneWidget);

        Navigator.of(
          tester.element(find.text('Kirim Pengajuan Material')),
        ).pop();
        await tester.pumpAndSettle();

        // 2. Validasi Material (approvalsMode = true): passes mode=approvals & shows Tolak / Setujui
        await tester.pumpWidget(
          const MaterialApp(
            home: MaterialRequestsPage(
              key: ValueKey('mr_approvals'),
              approvalsMode: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(lastModeParam, 'approvals');
        expect(find.text('Validasi Material'), findsOneWidget);
        expect(find.text('Tolak'), findsOneWidget);
        expect(find.text('Setujui'), findsOneWidget);

        // 3. Server 500 fallback uses cache when available without throwing
        simulateServerError = true;
        await tester.pumpWidget(
          const MaterialApp(
            home: MaterialRequestsPage(key: ValueKey('mr_server_err')),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Semen Tiga Roda'), findsOneWidget);

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'DatabaseBackupPage loads status, saves schedule, and runs Google Drive backup after confirmation',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        String savedSchedule = 'weekly';
        bool backupTriggered = false;

        final mockHttp = MockClient((req) async {
          final path = req.url.path;
          if (path.endsWith('/backup/status')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'schedule': savedSchedule,
                  'folder_name': 'Database-Backup',
                  'last_run_at': '',
                  'last_status': '',
                  'last_file_name': '',
                  'last_file_url': '',
                  'last_size_bytes': 0,
                  'last_error': '',
                  'last_trigger': '',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/backup/schedule')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            savedSchedule = body['schedule'].toString();
            return http.Response(
              jsonEncode({
                'success': true,
                'message': 'Jadwal backup disimpan.',
                'data': {
                  'schedule': savedSchedule,
                  'folder_name': 'Database-Backup',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/backup/drive-now')) {
            backupTriggered = true;
            return http.Response(
              jsonEncode({
                'success': true,
                'message':
                    'Backup database berhasil diunggah ke Google Drive/Database-Backup.',
                'data': {
                  'schedule': savedSchedule,
                  'folder_name': 'Database-Backup',
                  'last_run_at': '2026-12-09T21:40:00Z',
                  'last_status': 'success',
                  'last_file_name': 'simpro-db-2026-12-09.zip',
                  'last_file_url': 'https://drive.google.com/file/d/abc/view',
                  'last_size_bytes': 1024,
                  'last_error': '',
                  'last_trigger': 'manual',
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-backup'),
          connectivity: _WidgetTestConnectivity(),
          httpClient: mockHttp,
        );

        await tester.pumpWidget(const MaterialApp(home: DatabaseBackupPage()));
        await tester.pumpAndSettle();

        expect(find.text('Cadangan Rutin'), findsOneWidget);
        expect(find.text('Jadwal Simpan Otomatis'), findsOneWidget);
        expect(
          find.byKey(const Key('backup_schedule_chip_monthly')),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('backup_drive_now_button')),
        );
        await tester.tap(find.byKey(const Key('backup_drive_now_button')));
        await tester.pumpAndSettle();

        expect(find.text('Simpan Cadangan Sekarang?'), findsOneWidget);
        await tester.tap(find.text('Ya, Simpan'));
        await tester.pumpAndSettle();

        expect(backupTriggered, isTrue);
        expect(find.text('Cadangan Tersimpan'), findsOneWidget);
        await tester.tap(find.text('Selesai'));
        await tester.pumpAndSettle();
        expect(find.text('Data Aman Tersimpan'), findsOneWidget);
        expect(find.text('Salin Tautan'), findsOneWidget);

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'DocumentsPage renders monitor strip, segmented Aktif/Diarsipkan tabs with slide transition, and opens detail sheet',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        String lastTab = 'active';

        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/documents')) {
            lastTab = req.url.queryParameters['tab'] ?? 'active';
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 1,
                    'project_id': 10,
                    'project': {'id': 10, 'name': 'Proyek MBG'},
                    'name': lastTab == 'archived'
                        ? 'Arsip SPK Lama'
                        : 'Kontrak SPK Utama',
                    'category': 'kontrak',
                    'size': '1.2 MB',
                    'uploaded_by': 'Budi',
                    'is_archived': lastTab == 'archived',
                    'has_system_file': true,
                    'created_at': '2026-12-09T10:00:00Z',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-docs'),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 1,
          name: 'Owner Test',
          username: 'owner',
          role: 'owner',
          isOwner: true,
          token: 'tok-docs',
          permissions: [
            AppPermissions.documentsView,
            AppPermissions.documentsCreate,
            AppPermissions.documentsDelete,
          ],
        );

        await tester.pumpWidget(const MaterialApp(home: DocumentsPage()));
        await tester.pumpAndSettle();
        if (find.text('Lewati').evaluate().isNotEmpty) {
          await tester.tap(find.text('Lewati'));
          await tester.pumpAndSettle();
        }

        expect(find.text('Manajemen Dokumen'), findsOneWidget);
        expect(
          find.byKey(const Key('documents_monitor_strip')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('documents_tab_0')), findsNothing);
        expect(find.byKey(const Key('documents_tab_1')), findsNothing);
        expect(
          find.byKey(const Key('documents_archive_icon_button')),
          findsOneWidget,
        );
        expect(find.text('Kontrak SPK Utama'), findsOneWidget);

        await tester.ensureVisible(find.text('Kontrak SPK Utama'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kontrak SPK Utama'));
        await tester.pumpAndSettle();
        expect(find.text('Buka / Pratinjau Berkas'), findsOneWidget);

        Navigator.of(
          tester.element(find.text('Buka / Pratinjau Berkas')),
        ).pop();
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('documents_archive_icon_button')),
        );
        await tester.pumpAndSettle();
        expect(lastTab, 'archived');
        expect(find.text('Arsip Dokumen'), findsOneWidget);
        expect(find.text('Arsip SPK Lama'), findsOneWidget);

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'InvoicesPage focuses on Invoice Tagihan & Kwitansi Pembayaran with INV/KWT numbering, Jasa vs Material toggle, Terbilang, Custom Fields, and % discount/tax',
      (WidgetTester tester) async {
        final fakeRepo = _FakeInvoicesRepo(
          [],
          catalogOverride: const {
            'invoice': 'Invoice Tagihan',
            'receipt': 'Kwitansi Pembayaran',
          },
        );
        await tester.pumpWidget(
          MaterialApp(
            home: InvoicesPage(repository: fakeRepo, canCreateOverride: true),
          ),
        );
        await tester.pumpAndSettle();

        // Filter kategori teks panjang "Invoice Tagihan" lewat Bottom Sheet + reset cepat
        await tester.tap(find.byKey(const Key('invoice_type_filter_button')));
        await tester.pumpAndSettle();
        expect(find.text('Pilih Jenis Dokumen'), findsOneWidget);
        await tester.tap(find.text('Invoice Tagihan').last);
        await tester.pumpAndSettle();
        expect(find.text('Invoice Tagihan'), findsOneWidget);
        expect(
          find.byKey(const Key('invoice_type_reset_button')),
          findsOneWidget,
        );
        expect(find.text('Belum Lunas'), findsAtLeastNWidgets(1));

        await tester.tap(find.byKey(const Key('invoice_type_reset_button')));
        await tester.pumpAndSettle();
        expect(find.text('Semua Jenis'), findsOneWidget);

        // Buka pop-up buat dokumen: cek INV-000001 & hanya 2 kartu tipe
        await tester.tap(find.byKey(const Key('invoices_create_button')));
        await tester.pumpAndSettle();
        expect(find.text('INV-000001'), findsOneWidget);
        expect(
          find.byKey(const Key('create_invoice_auto_badge')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('create_invoice_type_card_spk')),
          findsNothing,
        );

        final sheetScrollable = find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .first;

        // Pindah ke Kwitansi Pembayaran -> cek KWT-000001 & mode ringkas
        await tester.tap(
          find.byKey(const Key('create_invoice_type_card_receipt')),
        );
        await tester.pumpAndSettle();
        expect(find.text('KWT-000001'), findsOneWidget);
        expect(
          find.byKey(const Key('create_invoice_payment_method_dropdown')),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('receipt_suggest_dp50')),
          120,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('receipt_suggest_dp50')));
        await tester.pumpAndSettle();
        expect(find.text('Pembayaran DP 50%'), findsOneWidget);

        // Kembali ke Invoice Tagihan -> cek suggestion DP 50% + toggle Jasa vs Material
        await tester.scrollUntilVisible(
          find.byKey(const Key('create_invoice_type_card_invoice')),
          -120,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('create_invoice_type_card_invoice')),
        );
        await tester.pumpAndSettle();
        expect(find.text('INV-000001'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const Key('invoice_suggest_dp50')),
          120,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('invoice_suggest_dp50')));
        await tester.pumpAndSettle();
        expect(find.text('Tagihan DP 50%'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(const Key('create_invoice_recipient_input')),
          120,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('create_invoice_recipient_input')),
          'PT Karya Nusantara',
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('create_invoice_subject_input')),
          120,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('create_invoice_subject_input')),
          'Tagihan Termin 1',
        );

        await tester.scrollUntilVisible(
          find.byKey(const Key('item_type_service_0')),
          120,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        // Default Jasa: dropdown satuan tidak muncul
        expect(find.byKey(const Key('item_unit_dropdown_0')), findsNothing);

        // Toggle ke Material -> dropdown satuan muncul, lalu kembali ke Jasa
        await tester.tap(find.byKey(const Key('item_type_material_0')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('item_unit_dropdown_0')), findsOneWidget);
        await tester.tap(find.byKey(const Key('item_type_service_0')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('item_unit_dropdown_0')), findsNothing);

        await tester.scrollUntilVisible(
          find.byKey(const Key('item_desc_0')),
          120,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('item_desc_0')),
          'Pekerjaan Struktur',
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('item_price_0')),
          120,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('item_price_0')),
          '1000000',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('create_invoice_terbilang_box')),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.byKey(const Key('create_invoice_advanced_toggle')),
          120,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('create_invoice_advanced_toggle')),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('create_invoice_discount_info')),
          120,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('create_invoice_discount_info')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('create_invoice_discount_percent_input')),
          '10',
        );
        await tester.enterText(
          find.byKey(const Key('create_invoice_tax_percent_input')),
          '11',
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('create_invoice_add_custom_field_button')),
          120,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('create_invoice_pick_signature_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('create_invoice_pick_legalisir_button')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('create_invoice_add_custom_field_button')),
        );
        await tester.pumpAndSettle();

        // Subtotal 1.000.000 - 10% (100.000) = 900.000; + PPN 11% (99.000) = 999.000
        expect(find.text('Rp 999.000'), findsOneWidget);

        await tester.tap(find.byKey(const Key('create_invoice_submit_button')));
        await tester.pumpAndSettle();

        expect(fakeRepo.createdPayloads.length, 1);
        expect(fakeRepo.createdPayloads.first['document_number'], 'INV-000001');
        expect(fakeRepo.createdPayloads.first['discount_percent'], 10.0);
        expect(fakeRepo.createdPayloads.first['tax_percent'], 11.0);
        expect(fakeRepo.createdPayloads.first['tax_amount'], 99000.0);
        expect(fakeRepo.createdPayloads.first['total'], 999000.0);
      },
    );

    testWidgets(
      'DocumentsPage supports 3-column monitor strip, project filter sheet, dynamic category metadata, custom fields, edit, download, and offline WiFi badge',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        await db.enqueueOutbox(
          kind: 'document',
          label: 'Upload Dokumen: Dokumen Offline Lapangan',
          method: 'POST',
          path: '/documents',
          payload: {
            'name': 'Dokumen Offline Lapangan',
            'category': 'laporan',
            'project_id': '10',
          },
        );

        String? lastUpdatedName;
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/documents') && req.method == 'GET') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 1,
                    'project_id': 10,
                    'project': {'id': 10, 'name': 'Proyek MBG'},
                    'name': 'Kontrak SPK Utama',
                    'category': 'kontrak',
                    'size': '1.2 MB',
                    'uploaded_by': 'Budi',
                    'is_archived': false,
                    'has_system_file': true,
                    'external_url': 'https://portal.example.com/spk-1',
                    'metadata': {'nomor_kontrak': 'SPK/AG/2026/001'},
                    'custom_fields': [
                      {'label': 'PIC', 'value': 'Andi'},
                    ],
                    'created_at': '2026-12-09T10:00:00Z',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path.endsWith('/documents/1') && req.method == 'POST') {
            lastUpdatedName = 'Updated via multipart';
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 1,
                  'project_id': 10,
                  'project': {'id': 10, 'name': 'Proyek MBG'},
                  'name': 'Kontrak SPK Utama',
                  'category': 'kontrak',
                  'size': '1.2 MB',
                  'uploaded_by': 'Budi',
                  'is_archived': false,
                  'has_system_file': true,
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path.endsWith('/projects')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 10,
                    'project_code': 'PRJ-010',
                    'name': 'Proyek MBG',
                    'status': 'aktif',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-docs-2'),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 1,
          name: 'Owner',
          username: 'owner',
          role: 'owner',
          roleLabel: 'Owner',
          isOwner: true,
          token: 'tok-docs-2',
          permissions: ['documents.view', 'documents.create'],
        );

        await tester.pumpWidget(const MaterialApp(home: DocumentsPage()));
        await tester.pumpAndSettle();

        // 3-column monitor strip
        expect(find.text('Dokumen Aktif'), findsOneWidget);
        expect(find.text('Diarsipkan'), findsWidgets);
        expect(find.text('Total Berkas'), findsOneWidget);

        // Offline pending WiFi badge for queued document
        expect(find.text('Dokumen Offline Lapangan'), findsOneWidget);
        expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);

        // Project filter bottom sheet
        await tester.tap(
          find.byKey(const Key('documents_project_filter_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Filter Proyek'), findsOneWidget);
        await tester.tap(find.text('PRJ-010 — Proyek MBG').last);
        await tester.pumpAndSettle();

        // Open detail sheet -> shows Unduh, Edit Dokumen, metadata, custom fields, URL Hasil Pekerjaan
        await tester.ensureVisible(find.text('Kontrak SPK Utama'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kontrak SPK Utama'));
        await tester.pumpAndSettle();
        expect(find.text('Unduh'), findsOneWidget);
        expect(find.text('Edit Dokumen'), findsOneWidget);
        expect(find.text('Salin URL Hasil Pekerjaan'), findsOneWidget);
        expect(find.text('PIC: Andi'), findsOneWidget);

        // Tap Edit Dokumen -> opens Edit Dokumen Proyek with dynamic fields, suggestion chips & custom fields
        await tester.tap(find.text('Edit Dokumen'));
        await tester.pumpAndSettle();
        expect(find.text('Edit Dokumen Proyek'), findsOneWidget);
        expect(find.text('Isi Cepat (Suggestion)'), findsOneWidget);
        expect(find.text('Tambah Kolom Custom'), findsOneWidget);
        expect(find.text('Nomor Kontrak / SPK'), findsOneWidget);

        // Submit edit and verify upload completes
        await tester.scrollUntilVisible(
          find.text('Simpan Perubahan'),
          120,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.text('Simpan Perubahan'));
        await tester.pumpAndSettle();
        expect(lastUpdatedName, 'Updated via multipart');

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'ReportsExportPage renders Pusat Laporan & Ekspor with 3-col monitor strip, presets, project bottom sheet, card preview, and recent exports tab',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/reports')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'available_report_types': ['proyek', 'keuangan', 'progres'],
                  'available_reports': [
                    {
                      'type': 'proyek',
                      'title': 'Laporan Proyek',
                      'description': 'Rekap proyek',
                      'filter_options': {
                        'aktif': 'Aktif',
                        'selesai': 'Selesai',
                      },
                    },
                    {
                      'type': 'keuangan',
                      'title': 'Laporan Keuangan',
                      'description': 'Arus kas',
                      'filter_options': {'income': 'Pemasukan'},
                    },
                    {
                      'type': 'progres',
                      'title': 'Laporan Progres',
                      'description': 'Progres fisik',
                      'filter_options': {'completed': 'Selesai (100%)'},
                    },
                  ],
                  'projects': [
                    {
                      'id': 10,
                      'project_code': 'PRJ-010',
                      'name': 'Proyek Gedung Utama',
                    },
                  ],
                  'recent_exports': [
                    {
                      'id': 99,
                      'user': 'Owner',
                      'action':
                          'mengekspor Laporan Proyek (pdf) untuk Semua Proyek',
                      'target': 'Sistem Laporan',
                      'created_at': '2026-12-10T09:00:00Z',
                    },
                  ],
                  'can_export': true,
                  'can_view_recent_exports': true,
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (req.url.path.endsWith('/reports/preview')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'report_type':
                      req.url.queryParameters['report_type'] ?? 'proyek',
                  'project_label': 'Semua Proyek',
                  'period_label': 'Semua Periode',
                  'headers': ['Kode Proyek', 'Nama Proyek', 'Lokasi'],
                  'rows': [
                    ['PRJ-010', 'Proyek Gedung Utama', 'Jakarta'],
                  ],
                  'total_count': 1,
                  'summary': [
                    {'label': 'Total Proyek', 'value': '1', 'tone': 'blue'},
                  ],
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-reports'),
          httpClient: mockHttp,
        );
        services.currentUserNotifier.value = const AuthenticationModel(
          id: 1,
          name: 'Owner',
          username: 'owner',
          role: 'owner',
          roleLabel: 'Owner',
          isOwner: true,
          token: 'tok-reports',
          permissions: [
            'reports.view',
            'reports.export',
            'reports.recent_exports',
          ],
        );

        await tester.pumpWidget(const MaterialApp(home: ReportsExportPage()));
        await tester.pumpAndSettle();
        if (find.text('Lewati').evaluate().isNotEmpty) {
          await tester.tap(find.text('Lewati'));
          await tester.pumpAndSettle();
        }

        expect(find.text('Laporan Proyek'), findsOneWidget);
        expect(find.byKey(const Key('reports_monitor_strip')), findsOneWidget);
        expect(find.text('Jenis Laporan Aktif'), findsOneWidget);
        expect(find.text('Total Data'), findsOneWidget);
        expect(find.text('Riwayat Unduh'), findsOneWidget);
        expect(find.text('Hari Ini'), findsOneWidget);
        expect(find.text('Bulan Ini'), findsOneWidget);

        // Searchable project bottom sheet
        await tester.ensureVisible(
          find.byKey(const Key('reports_project_filter_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('reports_project_filter_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pilih Proyek Laporan'), findsOneWidget);
        await tester.tap(find.text('PRJ-010 — Proyek Gedung Utama').last);
        await tester.pumpAndSettle();

        // Mobile card preview + Lihat Detail sheet
        await tester.scrollUntilVisible(
          find.text('Lihat Detail'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('Lihat Detail'));
        await tester.pumpAndSettle();
        expect(find.text('PRJ-010 — Proyek Gedung Utama'), findsWidgets);
        await tester.tap(find.text('Lihat Detail'));
        await tester.pumpAndSettle();
        expect(find.text('Detail Baris Laporan'), findsOneWidget);
        Navigator.of(tester.element(find.text('Detail Baris Laporan'))).pop();
        await tester.pumpAndSettle();

        // Switch to Riwayat Ekspor tab
        await tester.scrollUntilVisible(
          find.byKey(const Key('reports_tab_1')),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('reports_tab_1')));
        await tester.pumpAndSettle();
        expect(
          find.text('mengekspor Laporan Proyek (pdf) untuk Semua Proyek'),
          findsOneWidget,
        );

        await _disposeTestServices(tester);
      },
    );

    testWidgets(
      'ProfilePage renders ProgressModernHeader, 3-col monitor strip, Edit Profil, Ubah Sandi strength, Hak Akses Saya, and Outbox queue',
      (WidgetTester tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        final mockHttp = MockClient((req) async {
          if (req.url.path.endsWith('/auth/profile') && req.method == 'PUT') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'id': 1,
                  'name': 'Budi Baru',
                  'username': 'budi',
                  'email': 'budi@simpro.test',
                  'role': 'pengawas',
                  'role_label': 'Pengawas Lapangan',
                  'permissions': ['dashboard.view', 'projects.view'],
                },
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: {'content-type': 'application/json'},
          );
        });

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok-prof'),
          httpClient: mockHttp,
        );
        const testUser = AuthenticationModel(
          id: 1,
          name: 'Budi Lama',
          username: 'budi',
          email: 'budi@simpro.test',
          role: 'pengawas',
          roleLabel: 'Pengawas Lapangan',
          token: 'tok-prof',
          permissions: ['dashboard.view', 'projects.view'],
        );
        await services.sessionStore.saveSession(testUser);
        services.currentUserNotifier.value = testUser;

        await tester.pumpWidget(const MaterialApp(home: ProfilePage()));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('profile_back_button')), findsOneWidget);
        expect(find.byKey(const Key('profile_monitor_strip')), findsOneWidget);
        expect(find.text('Profil & Akun'), findsOneWidget);
        expect(find.text('Status Akun'), findsOneWidget);
        expect(find.text('Antrean Offline'), findsOneWidget);
        expect(find.text('Semua Data Tersinkron'), findsOneWidget);

        // Open Edit Profil sheet
        await tester.tap(find.byKey(const Key('profile_edit_button')));
        await tester.pumpAndSettle();
        expect(find.text('Edit Profil Akun'), findsOneWidget);
        expect(find.byKey(const Key('edit_profile_cancel_button')), findsOneWidget);
        expect(find.byKey(const Key('edit_profile_close_button')), findsOneWidget);
        await tester.enterText(
          find.byKey(const Key('edit_profile_name_field')),
          'Budi Baru',
        );
        await tester.tap(find.byKey(const Key('edit_profile_submit_button')));
        await tester.pumpAndSettle();
        expect(find.text('Profil Diperbarui'), findsOneWidget);
        await tester.tap(find.text('Selesai'));
        await tester.pumpAndSettle();

        // Open Hak Akses Saya modal
        ScaffoldMessenger.of(
          tester.element(find.byType(ProfileBody)),
        ).clearSnackBars();
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView).first, const Offset(0, -220));
        await tester.pumpAndSettle();
        final permissionsRow = find.byKey(
          const Key('profile_my_permissions_row'),
        );
        await Scrollable.ensureVisible(
          tester.element(permissionsRow),
          alignment: 0.4,
        );
        await tester.pumpAndSettle();
        await tester.tap(permissionsRow);
        await tester.pumpAndSettle();
        expect(find.text('Hak Akses Saya'), findsNWidgets(2));
        expect(
          find.text(
            'Membuka halaman Beranda dan melihat ringkasan utama proyek',
          ),
          findsOneWidget,
        );
        Navigator.of(tester.element(find.text('Hak Akses Saya').last)).pop();
        await tester.pumpAndSettle();

        await _disposeTestServices(tester);
      },
    );
  });
}
