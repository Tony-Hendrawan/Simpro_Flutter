// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simpro/core/db/app_database.dart';
import 'package:simpro/core/di/app_services.dart';
import 'package:simpro/core/network/connectivity_service.dart';
import 'package:simpro/core/storage/token_store.dart';
import 'package:simpro/features/authentication/domain/entities/authentication.dart';
import 'package:simpro/features/authentication/presentation/pages/authentication_page.dart';
import 'package:simpro/features/clients/presentation/pages/clients_page.dart';
import 'package:simpro/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:simpro/features/documents/presentation/pages/documents_page.dart';
import 'package:simpro/features/equipments/presentation/pages/equipments_page.dart';
import 'package:simpro/features/finance/presentation/pages/finance_page.dart';
import 'package:simpro/features/invoices/presentation/pages/invoices_page.dart';
import 'package:simpro/features/material_requests/presentation/pages/material_requests_page.dart';
import 'package:simpro/features/materials/presentation/pages/materials_page.dart';
import 'package:simpro/features/progress/presentation/pages/progress_history_page.dart';
import 'package:simpro/features/progress/presentation/pages/progress_report_page.dart';
import 'package:simpro/features/projects/presentation/pages/projects_page.dart';
import 'package:simpro/features/reports/presentation/pages/reports_export_page.dart';
import 'package:simpro/features/settings/presentation/pages/system_settings_page.dart';
import 'package:simpro/features/surveys/presentation/pages/survey_approvals_page.dart';
import 'package:simpro/features/surveys/presentation/pages/survey_submission_page.dart';
import 'package:simpro/features/surveys/presentation/pages/surveys_page.dart';
import 'package:simpro/features/users/presentation/pages/users_management_page.dart';

class _OnlineConnectivity extends ConnectivityService {
  _OnlineConnectivity() : super(Connectivity());
  @override
  bool get isOnline => true;
  @override
  Future<bool> checkOnline() async => true;
}

Future<void> _loadRealFonts() async {
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/home/daviz/develop/flutter';
  final fontDir = '$flutterRoot/bin/cache/artifacts/material_fonts';

  final robotoLoader = FontLoader('Roboto');
  for (final name in [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
  ]) {
    final file = File('$fontDir/$name');
    if (file.existsSync()) {
      final bytes = await file.readAsBytes();
      robotoLoader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
  }
  await robotoLoader.load();

  final iconsFile = File('$fontDir/MaterialIcons-Regular.otf');
  if (iconsFile.existsSync()) {
    final bytes = await iconsFile.readAsBytes();
    final iconsLoader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await iconsLoader.load();
  }
}

const _ownerUser = Authentication(
  id: 1,
  name: 'Hendra Wijaya',
  username: 'owner',
  role: 'owner',
  roleLabel: 'Pemilik Sistem (Owner)',
  isOwner: true,
  token: 'capture-token',
  permissions: [
    'dashboard.view',
    'projects.view',
    'projects.create',
    'projects.edit',
    'clients.view',
    'clients.create',
    'site_surveys.view',
    'site_surveys.create',
    'site_surveys.approve',
    'progress.view',
    'progress.create',
    'materials.view',
    'materials.create',
    'material_requests.view',
    'material_requests.create',
    'material_requests.approve',
    'equipments.view',
    'finance.view',
    'finance.create',
    'invoices.view',
    'invoices.create',
    'documents.view',
    'documents.create',
    'reports.view',
    'reports.export',
    'users.view',
    'users.create',
    'settings.view',
    'settings.edit',
  ],
);

MockClient _buildRichMockHttp() {
  return MockClient((request) async {
    final p = request.url.path;
    Map<String, dynamic> body = {'success': true, 'data': []};

    if (p.endsWith('/dashboard')) {
      body = {
        'success': true,
        'data': {
          'stats': {
            'active_projects': 5,
            'finished_projects': 12,
            'total_projects': 17,
            'total_budget': 4850000000,
            'total_spent': 2340000000,
            'total_rab': 'Rp 4,85 M',
            'realisasi_biaya': 'Rp 2,34 M',
            'sisa_anggaran': 'Rp 2,51 M',
            'realisasi_percent': 48,
            'budget_status': 'Aman',
          },
          'unread_notifications_count': 3,
          'capabilities': {
            'can_view_projects': true,
            'can_view_finance': true,
            'can_view_materials': true,
            'can_view_approvals': true,
          },
          'widgets': {
            'kpi_cards': true,
            'project_progress': true,
            'recent_activities': true,
          },
          'project_progress': [
            {
              'id': 1,
              'name': 'Gedung Graha Nusantara',
              'progress': 68,
              'status': 'aktif',
            },
            {
              'id': 2,
              'name': 'Apartemen Harmoni Tower B',
              'progress': 42,
              'status': 'aktif',
            },
          ],
          'recent_activities': [
            {
              'id': 1,
              'user': 'Andi Pratama',
              'action': 'Mengajukan progres harian Gedung Graha Nusantara (68%)',
              'target': 'Progres Proyek',
              'time_ago': '10 menit lalu',
            },
            {
              'id': 2,
              'user': 'Siti Rahma',
              'action': 'Menerbitkan Invoice INV/018/XII/2026 sebesar Rp 350 Jt',
              'target': 'Invoice',
              'time_ago': '1 jam lalu',
            },
            {
              'id': 3,
              'user': 'Hendra Wijaya',
              'action': 'Login berhasil (Aplikasi Mobile)',
              'target': 'Autentikasi',
              'time_ago': '2 jam lalu',
            },
          ],
        },
      };
    } else if (p.endsWith('/notifications')) {
      body = {
        'success': true,
        'data': [
          {
            'id': 'n1',
            'type': 'site_survey',
            'title': 'Survei Lokasi Menunggu Validasi',
            'message': 'Survei Proyek Gedung Graha Nusantara siap ditinjau.',
            'is_read': false,
            'time_ago': '5 menit lalu',
          },
          {
            'id': 'n2',
            'type': 'material_request',
            'title': 'Pengajuan Material Baru',
            'message': 'Permintaan 120 Sak Semen Portland untuk Apartemen Harmoni.',
            'is_read': false,
            'time_ago': '35 menit lalu',
          },
          {
            'id': 'n3',
            'type': 'invoice',
            'title': 'Pembayaran Invoice Diterima',
            'message': 'INV/015/XI/2026 senilai Rp 250.000.000 telah lunas.',
            'is_read': true,
            'time_ago': 'Kemarin',
          },
        ],
        'meta': {'unread_count': 2},
      };
    } else if (p.endsWith('/projects')) {
      body = {
        'success': true,
        'data': [
          {
            'id': 1,
            'project_code': 'PRJ-2026-001',
            'name': 'Gedung Graha Nusantara',
            'client_name': 'PT Nusantara Konstruksi',
            'location': 'Jakarta Selatan',
            'status': 'aktif',
            'progress': 68,
            'budget': 2500000000,
            'spent': 1420000000,
            'start_date': '2026-02-01',
            'end_date': '2026-12-20',
          },
          {
            'id': 2,
            'project_code': 'PRJ-2026-002',
            'name': 'Apartemen Harmoni Tower B',
            'client_name': 'PT Maju Bersama',
            'location': 'Tangerang',
            'status': 'aktif',
            'progress': 42,
            'budget': 1850000000,
            'spent': 720000000,
            'start_date': '2026-04-15',
            'end_date': '2027-03-30',
          },
        ],
      };
    } else if (p.endsWith('/clients')) {
      body = {
        'success': true,
        'data': [
          {
            'id': 1,
            'name': 'Budi Hartono',
            'company': 'PT Nusantara Konstruksi',
            'category': 'Klien Korporat',
            'phone': '0812-3456-7890',
            'email': 'budi@nusantarakonstruksi.co.id',
            'address': 'Jl. Sudirman Kav. 45, Jakarta',
            'projects_count': 3,
          },
          {
            'id': 2,
            'name': 'Dewi Anggraini',
            'company': 'PT Maju Bersama',
            'category': 'Developer Properti',
            'phone': '0813-9876-5432',
            'email': 'dewi@majubersama.id',
            'address': 'BSD City, Tangerang',
            'projects_count': 2,
          },
        ],
      };
    } else if (p.endsWith('/site-surveys')) {
      body = {
        'success': true,
        'data': [
          {
            'id': 1,
            'project_id': 1,
            'project_name': 'Gedung Graha Nusantara',
            'status': 'submitted',
            'status_label': 'Diajukan',
            'area_size': 1250,
            'survey_date': '2026-12-05',
            'notes': 'Struktur tanah stabil, akses alat berat memadai.',
            'surveyor_name': 'Andi Pratama',
          },
          {
            'id': 2,
            'project_id': 2,
            'project_name': 'Apartemen Harmoni Tower B',
            'status': 'approved',
            'status_label': 'Disetujui',
            'area_size': 980,
            'survey_date': '2026-11-28',
            'notes': 'Elevasi drainase telah sesuai gambar kerja.',
            'surveyor_name': 'Rizky Saputra',
          },
        ],
      };
    } else if (p.endsWith('/progress')) {
      body = {
        'success': true,
        'data': [
          {
            'id': 1,
            'project_id': 1,
            'project_name': 'Gedung Graha Nusantara',
            'progress': 68,
            'report_date': '2026-12-07',
            'notes': 'Pengecoran plat lantai 4 selesai 100%, lanjut bekisting kolom.',
            'reporter_name': 'Andi Pratama',
          },
          {
            'id': 2,
            'project_id': 2,
            'project_name': 'Apartemen Harmoni Tower B',
            'progress': 42,
            'report_date': '2026-12-06',
            'notes': 'Pemasangan tulangan besi basement tahap 2.',
            'reporter_name': 'Rizky Saputra',
          },
        ],
      };
    } else if (p.endsWith('/materials')) {
      body = {
        'success': true,
        'data': [
          {
            'id': 1,
            'name': 'Semen Portland 50kg',
            'unit': 'Sak',
            'stock': 240,
            'minimum_stock': 50,
            'category': 'Struktur',
          },
          {
            'id': 2,
            'name': 'Besi Beton Ulir 13mm',
            'unit': 'Batang',
            'stock': 25,
            'minimum_stock': 40,
            'category': 'Struktur',
          },
        ],
      };
    } else if (p.endsWith('/material-requests')) {
      body = {
        'success': true,
        'data': [
          {
            'id': 1,
            'project_id': 1,
            'project_name': 'Gedung Graha Nusantara',
            'item_name': 'Semen Portland 50kg',
            'quantity': 120,
            'unit': 'Sak',
            'status': 'pending',
            'requester_name': 'Andi Pratama',
          },
        ],
      };
    } else if (p.endsWith('/material-requests/options')) {
      body = {
        'success': true,
        'data': {
          'projects': [
            {'id': 1, 'name': 'Gedung Graha Nusantara'},
          ],
          'materials': [
            {'id': 1, 'name': 'Semen Portland 50kg', 'unit': 'Sak'},
          ],
        },
      };
    } else if (p.endsWith('/equipments')) {
      body = {
        'success': true,
        'data': [
          {
            'id': 1,
            'code': 'EQ-EXC-01',
            'name': 'Excavator Komatsu PC200',
            'status': 'tersedia',
            'condition': 'Baik',
          },
          {
            'id': 2,
            'code': 'EQ-MIX-04',
            'name': 'Concrete Mixer 500L',
            'status': 'dipakai',
            'project_name': 'Gedung Graha Nusantara',
            'condition': 'Baik',
          },
        ],
      };
    } else if (p.endsWith('/finance')) {
      body = {
        'success': true,
        'summary': {
          'total_income': 1850000000,
          'total_expense': 940000000,
          'balance': 910000000,
        },
        'data': [
          {
            'id': 1,
            'type': 'income',
            'title': 'Pembayaran Termin 2 Graha Nusantara',
            'category': 'Termin Proyek',
            'amount': 750000000,
            'date': '2026-12-04',
            'project_name': 'Gedung Graha Nusantara',
          },
          {
            'id': 2,
            'type': 'expense',
            'title': 'Pembelian Besi & Semen Tahap 3',
            'category': 'Material',
            'amount': 185000000,
            'date': '2026-12-02',
            'project_name': 'Gedung Graha Nusantara',
          },
        ],
      };
    } else if (p.endsWith('/invoices')) {
      body = {
        'success': true,
        'data': [
          {
            'id': 101,
            'document_type': 'invoice',
            'type_label': 'Invoice',
            'document_number': 'INV/018/XII/2026',
            'subject': 'Termin Pekerjaan Struktur Lt. 4',
            'issued_date': '2026-12-05',
            'recipient_name': 'PT Nusantara Konstruksi',
            'total_amount': 350000000,
            'status': 'unpaid',
            'status_label': 'Belum Lunas',
            'project_id': 1,
            'project_name': 'Gedung Graha Nusantara',
          },
          {
            'id': 102,
            'document_type': 'receipt',
            'type_label': 'Kwitansi',
            'document_number': 'KWT/015/XI/2026',
            'subject': 'Pelunasan Termin Pondasi',
            'issued_date': '2026-11-22',
            'recipient_name': 'PT Maju Bersama',
            'total_amount': 250000000,
            'status': 'paid',
            'status_label': 'Lunas',
          },
        ],
      };
    } else if (p.endsWith('/documents')) {
      body = {
        'success': true,
        'data': [
          {
            'id': 1,
            'name': 'Kontrak Kerja Induk Graha Nusantara.pdf',
            'category': 'Kontrak',
            'project_id': 1,
            'project_name': 'Gedung Graha Nusantara',
            'uploaded_at': '2026-11-10',
          },
          {
            'id': 2,
            'name': 'Gambar Kerja Struktur Lantai 4.pdf',
            'category': 'Teknis',
            'project_id': 1,
            'project_name': 'Gedung Graha Nusantara',
            'uploaded_at': '2026-12-01',
          },
        ],
      };
    } else if (p.endsWith('/reports')) {
      body = {
        'success': true,
        'data': {
          'available_report_types': [
            'project_summary',
            'finance_ledger',
            'material_stock',
          ],
          'projects': [
            {'id': 1, 'name': 'Gedung Graha Nusantara'},
            {'id': 2, 'name': 'Apartemen Harmoni Tower B'},
          ],
          'recent_exports': [
            {
              'id': 1,
              'title': 'Laporan Keuangan Q4 2026',
              'format': 'pdf',
              'created_at': '2026-12-06',
            },
          ],
        },
      };
    } else if (p.endsWith('/users')) {
      body = {
        'success': true,
        'data': [
          {
            'id': 1,
            'name': 'Hendra Wijaya',
            'username': 'owner',
            'email': 'owner@arthamasgraha.tech',
            'role': 'owner',
            'role_label': 'Owner',
            'is_active': true,
          },
          {
            'id': 2,
            'name': 'Andi Pratama',
            'username': 'pengawas1',
            'email': 'andi@arthamasgraha.tech',
            'role': 'pengawas',
            'role_label': 'Pengawas Lapangan',
            'is_active': true,
          },
        ],
      };
    } else if (p.endsWith('/settings')) {
      body = {
        'success': true,
        'data': {
          'company_name': 'PT Arthamas Graha',
          'app_name': 'SIMPRO Mobile',
          'company_email': 'info@arthamasgraha.tech',
          'company_phone': '021-555-8899',
          'company_address': 'Jakarta Selatan, Indonesia',
        },
      };
    }

    return http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json'},
    );
  });
}

void main() {
  late AppDatabase db;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await _loadRealFonts();
  });

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    AppServices.initForTesting(
      db: db,
      tokenStore: MemoryTokenStore('capture-token'),
      connectivity: _OnlineConnectivity(),
      httpClient: _buildRichMockHttp(),
    );
    AppServices.instance.currentUserNotifier.value = _ownerUser;
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> capturePage(
    WidgetTester tester,
    String filename,
    Widget page,
  ) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          fontFamily: 'Roboto',
          useMaterial3: true,
          scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        ),
        home: page,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/$filename'),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('Capture Login & 4 Dashboard Tabs', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await capturePage(tester, '01_welcome_login.png', const AuthenticationPage());

    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Roboto', useMaterial3: true),
        home: DashboardPage(
          userOverride: _ownerUser,
          currentDateOverride: DateTime(2026, 12, 8),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/02_beranda.png'),
    );

    await tester.tap(find.text('Modul'));
    await tester.pump(const Duration(milliseconds: 450));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/03_modul.png'),
    );

    await tester.tap(find.text('Notifikasi'));
    await tester.pump(const Duration(milliseconds: 450));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/04_notifikasi.png'),
    );

    await tester.tap(find.text('Profil'));
    await tester.pump(const Duration(milliseconds: 450));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../docs/screenshots/05_profil.png'),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('Capture Operasional & Proyek Screens', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await capturePage(tester, '06_proyek.png', const ProjectsPage());
    await capturePage(tester, '07_klien.png', const ClientsPage());
    await capturePage(tester, '08_survei.png', const SurveysPage());
    await capturePage(tester, '09_validasi_survei.png', const SurveyApprovalsPage());
    await capturePage(tester, '10_pengajuan_survei.png', const SurveySubmissionPage());
    await capturePage(tester, '11_laporan_progres.png', const ProgressReportPage());
    await capturePage(tester, '12_riwayat_progres.png', const ProgressHistoryPage());
  });

  testWidgets('Capture Logistik, Keuangan, Dokumen & Admin Screens', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await capturePage(tester, '13_material.png', const MaterialsPage());
    await capturePage(tester, '14_pengajuan_material.png', const MaterialRequestsPage());
    await capturePage(tester, '15_peralatan.png', const EquipmentsPage());
    await capturePage(tester, '16_keuangan.png', const FinancePage());
    await capturePage(tester, '17_invoice.png', const InvoicesPage());
    await capturePage(tester, '18_dokumen.png', const DocumentsPage());
    await capturePage(tester, '19_ekspor_laporan.png', const ReportsExportPage());
    await capturePage(tester, '20_pengguna.png', const UsersManagementPage());
    await capturePage(tester, '21_pengaturan_sistem.png', const SystemSettingsPage());
  });
}
