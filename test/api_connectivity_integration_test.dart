import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:simpro/core/db/app_database.dart';
import 'package:simpro/core/di/app_services.dart';
import 'package:simpro/core/network/connectivity_service.dart';
import 'package:simpro/core/storage/token_store.dart';
import 'package:simpro/features/clients/data/repositories/clients_repository.dart';
import 'package:simpro/features/dashboard/data/data_sources/dashboard_remote_data_source.dart';
import 'package:simpro/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:simpro/features/documents/data/repositories/documents_repository.dart';
import 'package:simpro/features/equipments/data/repositories/equipments_repository.dart';
import 'package:simpro/features/finance/data/repositories/finance_repository.dart';
import 'package:simpro/features/invoices/data/repositories/invoices_repository.dart';
import 'package:simpro/features/material_requests/data/repositories/material_requests_repository.dart';
import 'package:simpro/features/materials/data/repositories/materials_repository.dart';
import 'package:simpro/features/notifications/data/repositories/notification_repository.dart';
import 'package:simpro/features/progress/data/repositories/progress_repository.dart';
import 'package:simpro/features/projects/data/repositories/projects_repository.dart';
import 'package:simpro/features/reports/data/repositories/reports_repository.dart';
import 'package:simpro/features/settings/data/repositories/system_settings_repository.dart';
import 'package:simpro/features/surveys/data/repositories/surveys_repository.dart';
import 'package:simpro/features/users/data/repositories/users_repository.dart';

class _AlwaysOnlineConnectivity extends ConnectivityService {
  _AlwaysOnlineConnectivity() : super(Connectivity());
  @override
  bool get isOnline => true;
  @override
  Future<bool> checkOnline() async => true;
}

void main() {
  late AppDatabase db;
  final hitPaths = <String>[];

  setUp(() {
    hitPaths.clear();
    db = AppDatabase(NativeDatabase.memory());
    final mockHttp = MockClient((request) async {
      hitPaths.add(request.url.path);
      final p = request.url.path;

      Map<String, dynamic> body = {'success': true, 'data': {}};
      if (p.endsWith('/dashboard')) {
        body = {
          'success': true,
          'data': {
            'stats': {
              'active_projects': 2,
              'finished_projects': 1,
              'total_budget': 2700000000,
              'total_spent': 277500000,
            },
            'unread_notifications_count': 3,
          },
        };
      } else if (p.endsWith('/projects')) {
        body = {
          'success': true,
          'data': [
            {
              'id': 1,
              'project_code': 'PRJ-2026-001',
              'name': 'Gedung Graha Nusantara',
              'location': 'Jakarta',
              'status': 'aktif',
              'progress': 52,
              'budget': 2000000000,
              'spent': 277500000,
            },
          ],
        };
      } else if (p.endsWith('/site-surveys')) {
        body = {
          'success': true,
          'data': [
            {'id': 1, 'project_id': 1, 'status': 'pending', 'area_size': 1250},
          ],
        };
      } else if (p.endsWith('/progress')) {
        body = {
          'success': true,
          'data': [
            {'id': 1, 'project_id': 1, 'progress': 52, 'notes': 'Lantai 2 selesai'},
          ],
        };
      } else if (p.endsWith('/materials')) {
        body = {
          'success': true,
          'data': [
            {'id': 1, 'name': 'Semen Portland', 'unit': 'Sak', 'stock': 240, 'minimum_stock': 50},
          ],
        };
      } else if (p.endsWith('/materials/project-items')) {
        body = {'success': true, 'data': []};
      } else if (p.endsWith('/materials/transactions')) {
        body = {'success': true, 'data': []};
      } else if (p.endsWith('/material-requests')) {
        body = {
          'success': true,
          'data': [
            {'id': 1, 'project_id': 1, 'item_name': 'Semen Portland', 'quantity': 35, 'unit': 'Sak', 'status': 'pending'},
          ],
        };
      } else if (p.endsWith('/material-requests/options')) {
        body = {'success': true, 'data': {'projects': [], 'materials': []}};
      } else if (p.endsWith('/equipments')) {
        body = {
          'success': true,
          'data': [
            {'id': 1, 'code': 'EQ-EXC-01', 'name': 'Excavator PC200', 'status': 'tersedia'},
          ],
        };
      } else if (p.endsWith('/equipments/rentals')) {
        body = {'success': true, 'data': []};
      } else if (p.endsWith('/documents')) {
        body = {
          'success': true,
          'data': [
            {'id': 1, 'name': 'Kontrak Kerja Induk', 'category': 'kontrak', 'project_id': 1},
          ],
        };
      } else if (p.endsWith('/invoices')) {
        body = {
          'success': true,
          'data': [
            {'id': 1, 'document_type': 'invoice', 'document_number': 'INV-001', 'recipient_name': 'PT Nusantara', 'total_amount': 750000000},
          ],
        };
      } else if (p.endsWith('/finance')) {
        body = {
          'success': true,
          'summary': {'total_income': 750000000, 'total_expense': 277500000, 'balance': 472500000},
          'data': [],
        };
      } else if (p.endsWith('/clients')) {
        body = {
          'success': true,
          'data': [
            {'id': 1, 'name': 'Budi Hartono', 'company': 'PT Nusantara Konstruksi', 'category': 'Klien Korporat'},
          ],
        };
      } else if (p.endsWith('/reports')) {
        body = {
          'success': true,
          'data': {
            'available_report_types': ['project_summary', 'finance_ledger'],
            'projects': [{'id': 1, 'name': 'Gedung Graha Nusantara'}],
          },
        };
      } else if (p.endsWith('/users')) {
        body = {
          'success': true,
          'data': [
            {'id': 1, 'name': 'Owner', 'username': 'owner', 'role': 'owner'},
          ],
        };
      } else if (p.endsWith('/notifications')) {
        body = {
          'success': true,
          'data': [],
          'meta': {'unread_count': 3},
        };
      } else if (p.endsWith('/settings')) {
        body = {
          'success': true,
          'data': {'company_name': 'CV Arthamas Graha', 'app_name': 'SIMPRO'},
        };
      }

      return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'});
    });

    AppServices.initForTesting(
      db: db,
      tokenStore: MemoryTokenStore('test-token'),
      connectivity: _AlwaysOnlineConnectivity(),
      httpClient: mockHttp,
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('All 15 SIMPRO API v1 modules wire cleanly through Repositories and SQLite cache', () async {
    final dashResult = await DashboardRepositoryImpl(
      remoteDataSource: DashboardRemoteDataSource(),
    ).getDashboardSummary();
    dashResult.fold(
      (err) => fail('Dashboard API failed: $err'),
      (dash) => expect(dash.activeProjects, 2),
    );

    final projects = await ProjectsRepository().fetchProjects();
    expect(projects.projects.length, 1);

    final surveys = await SurveysRepository().fetchSurveys();
    expect(surveys.surveys.length, 1);

    final progress = await ProgressRepository().fetchReports();
    expect(progress.reports.length, 1);

    final materials = await MaterialsRepository().fetchCatalog();
    expect(materials.materials.length, 1);

    final mReq = await MaterialRequestsRepository().fetchRequests();
    expect(mReq.requests.length, 1);

    final eq = await EquipmentsRepository().fetchEquipments();
    expect(eq.equipments.length, 1);

    final docs = await DocumentsRepository().fetchDocuments(
      tab: 'active',
      category: 'all',
      search: '',
    );
    expect(docs.documents.length, 1);

    final inv = await InvoicesRepository().fetchInvoices();
    expect(inv.items.length, 1);

    final fin = await FinanceRepository().fetchFinance();
    expect(fin.totalIncome, 750000000);

    final clients = await ClientsRepository().fetchClients();
    expect(clients.clients.length, 1);

    final rep = await ReportsRepository().fetchMetadata();
    expect(rep.availableTypes, contains('project_summary'));

    final users = await UsersRepository().fetchUsers();
    expect(users.users.length, 1);

    final notif = await NotificationRepository().fetchNotifications();
    expect(notif.unreadCount, 3);

    final settings = await SystemSettingsRepository().fetchSettings();
    expect(settings.companyName, 'CV Arthamas Graha');

    expect(hitPaths.length, greaterThanOrEqualTo(15));
  });
}
