import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:simpro/core/config/app_config.dart';
import 'package:simpro/core/db/app_database.dart';
import 'package:simpro/core/di/app_services.dart';
import 'package:simpro/core/network/api_client.dart';
import 'package:simpro/core/network/api_exception.dart';
import 'package:simpro/core/network/connectivity_service.dart';
import 'package:simpro/core/storage/token_store.dart';
import 'package:simpro/core/sync/outbox_service.dart';
import 'package:simpro/core/ui/app_components.dart';
import 'package:simpro/core/ui/app_formatters.dart';
import 'package:simpro/features/authentication/data/models/authentication_model.dart';
import 'package:simpro/features/dashboard/data/data_sources/dashboard_remote_data_source.dart';
import 'package:simpro/features/dashboard/data/models/dashboard_model.dart';
import 'package:simpro/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:simpro/features/clients/data/repositories/clients_repository.dart';
import 'package:simpro/features/invoices/data/repositories/invoices_repository.dart';
import 'package:simpro/features/invoices/domain/entities/company_document_entity.dart';
import 'package:simpro/features/material_requests/data/repositories/material_requests_repository.dart';
import 'package:simpro/features/materials/data/repositories/materials_repository.dart';

class _FakeDashboardRemoteDataSource extends DashboardRemoteDataSource {
  Map<String, dynamic>? nextResponse;
  Object? nextError;

  _FakeDashboardRemoteDataSource();

  @override
  Future<Map<String, dynamic>> fetchDashboardRaw() async {
    final err = nextError;
    if (err != null) throw err;
    return nextResponse ?? const <String, dynamic>{};
  }
}

class _FakeConnectivityService extends ConnectivityService {
  bool onlineState;

  _FakeConnectivityService(this.onlineState) : super(Connectivity());

  @override
  bool get isOnline => onlineState;

  @override
  Future<bool> checkOnline() async => onlineState;
}

class _SwitchableConnectivityService extends ConnectivityService {
  final StreamController<bool> _statusController =
      StreamController<bool>.broadcast();
  bool onlineState;

  _SwitchableConnectivityService(this.onlineState) : super(Connectivity());

  @override
  bool get isOnline => onlineState;

  @override
  Stream<bool> get onlineStream => _statusController.stream;

  @override
  Future<bool> checkOnline() async => onlineState;

  void setOnline(bool value) {
    onlineState = value;
    _statusController.add(value);
  }

  @override
  Future<void> dispose() async {
    await _statusController.close();
    await super.dispose();
  }
}

void main() {
  group('AppConfig dynamic URL normalization', () {
    test('normalizes bare public domain to https + /api/v1', () {
      expect(
        AppConfig.normalize('simpro.arthamasgraha.com'),
        'https://simpro.arthamasgraha.com/api/v1',
      );
      expect(
        AppConfig.normalize('https://api.example.com/api/v1/'),
        'https://api.example.com/api/v1',
      );
    });

    test('normalizes local IP and localhost with http', () {
      expect(
        AppConfig.normalize('192.168.1.25:8000'),
        'http://192.168.1.25:8000/api/v1',
      );
      expect(
        AppConfig.normalize('10.0.2.2:8000/api/v1'),
        'http://10.0.2.2:8000/api/v1',
      );
    });
  });

  group('AuthenticationModel Laravel API v1 envelope', () {
    test('parses UserResource payload and evaluates dynamic permissions', () {
      final auth = AuthenticationModel.fromJson({
        'success': true,
        'message': 'Login berhasil.',
        'data': {
          'user': {
            'id': 7,
            'name': 'Andi Wijaya',
            'username': 'pengawas',
            'role': 'pengawas',
            'role_label': 'Pengawas Lapangan',
            'is_owner': false,
            'can_manage_permissions': false,
            'roles': ['pengawas'],
            'permissions': [
              'dashboard.view',
              'dashboard.activities',
              'progress.create',
            ],
          },
          'token': 'sanctum-token-123',
          'token_type': 'Bearer',
        },
      });

      expect(auth.id, 7);
      expect(auth.username, 'pengawas');
      expect(auth.roleLabel, 'Pengawas Lapangan');
      expect(auth.token, 'sanctum-token-123');
      expect(auth.can('dashboard.activities'), isTrue);
      expect(auth.can('progress.create'), isTrue);
      expect(auth.can('finance.view'), isFalse);
    });
  });

  group('Drift OutboxService offline-to-online sync', () {
    late AppDatabase db;
    late MemoryTokenStore tokenStore;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      tokenStore = MemoryTokenStore('bearer-test-token');
    });

    tearDown(() async {
      await db.close();
    });

    test('ClientsRepository stores offline create in cache and outbox', () async {
      final conn = _FakeConnectivityService(false);
      var calls = 0;
      final mockHttp = MockClient((req) async {
        calls++;
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Tersimpan',
            'data': {
              'id': 7,
              'name': 'Klien Online',
              'email': 'online@example.test',
              'phone': '0812',
              'address': 'Jakarta',
              'category': 'Klien',
            },
          }),
          201,
        );
      });
      AppServices.initForTesting(
        db: db,
        tokenStore: tokenStore,
        connectivity: conn,
        httpClient: mockHttp,
      );

      final model = await ClientsRepository().createClient({
        'name': 'Klien Offline',
        'email': 'offline@example.test',
        'phone': '0800',
        'address': 'Bandung',
        'category': 'Klien',
      });

      expect(model.id, lessThan(0));
      expect(calls, 0);
      expect((await db.pendingOutbox()).single.kind, 'client.create');
      final cached = await db.readCacheMap('clients.list.all');
      expect((cached?['items'] as List).single['name'], 'Klien Offline');
      expect((cached?['items'] as List).single['is_pending_sync'], true);

      // Response server yang belum memuat data lokal tidak boleh menghilangkan kartu pending.
      final merged = await ClientsRepository().fetchClients();
      expect(
        merged.clients.any((client) => client.name == 'Klien Offline'),
        isTrue,
      );
      expect(merged.clients.first.isPendingSync, isTrue);

      conn.onlineState = true;
      final result = await AppServices.instance.outbox.flushPending();
      expect(result.syncedCount, 1);
      expect(calls, 1);
      expect(await db.pendingOutbox(), isEmpty);
    });

    test('stores local/server ID mapping', () async {
      await db.saveEntityIdMapping(
        entityType: 'client',
        localId: '-100',
        serverId: '42',
      );
      expect(await db.resolveEntityId('-100'), '42');
      expect((await db.allEntityIdMappings()).single.serverId, '42');
    });

    test('marks server conflict and local projection as conflict', () async {
      final conn = _FakeConnectivityService(true);
      final mockHttp = MockClient(
        (_) async => http.Response(
          jsonEncode({'success': false, 'message': 'Data berubah di server.'}),
          409,
        ),
      );
      final outbox = OutboxService(
        db: db,
        apiClient: ApiClient(client: mockHttp, tokenReader: tokenStore.read),
        connectivity: conn,
        enableWorkmanager: false,
      );
      await outbox.enqueueOnly(
        kind: 'finance.transaction.update',
        entityType: 'finance_transaction',
        operation: 'update',
        serverEntityId: '10',
        label: 'Ubah transaksi',
        method: 'PATCH',
        path: '/finance/transactions/10',
        payload: {'amount': 100},
      );
      final result = await outbox.flushPending();
      expect(result.failedCount, 1);
      expect((await db.allOutbox()).single.status, 'conflict');
      expect(
        (await db.localEntity('finance_transaction', '10'))?.status,
        'conflict',
      );
    });

    test(
      'queues offline write then automatically uploads when online',
      () async {
        final conn = _FakeConnectivityService(false);
        String? capturedAuthHeader;
        String? capturedPath;
        Map<String, dynamic>? capturedBody;
        var syncNotifications = 0;

        final mockHttp = MockClient((req) async {
          capturedAuthHeader = req.headers['Authorization'];
          capturedPath = req.url.path;
          capturedBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({'success': true, 'message': 'Tersimpan', 'data': {}}),
            201,
          );
        });

        final apiClient = ApiClient(
          client: mockHttp,
          tokenReader: tokenStore.read,
        );
        final outbox = OutboxService(
          db: db,
          apiClient: apiClient,
          connectivity: conn,
          enableWorkmanager: false,
          onItemSynced: (_) => syncNotifications++,
        );

        // 1. User dalam kondisi offline saat input pengajuan material
        final outcome = await outbox.submitOrQueue(
          kind: 'material_request.create',
          label: 'Semen 50 Sak — Proyek A',
          method: 'POST',
          path: '/material-requests',
          payload: {'project_id': 1, 'quantity': 50},
        );

        expect(outcome.status, EnqueueStatus.queuedOffline);
        expect((await db.pendingOutbox()).length, 1);

        // 2. Internet kembali menyala -> flushPending mengirim ke server
        conn.onlineState = true;
        final flushRes = await outbox.flushPending();

        expect(flushRes.syncedCount, 1);
        expect(flushRes.failedCount, 0);
        expect(capturedAuthHeader, 'Bearer bearer-test-token');
        expect(capturedPath, '/api/v1/material-requests');
        expect(capturedBody?['quantity'], 50);
        expect((await db.allOutbox()), isEmpty);
        expect(syncNotifications, 1);
      },
    );

    test(
      'automatically flushes when connectivity changes back online',
      () async {
        final conn = _SwitchableConnectivityService(false);
        addTearDown(conn.dispose);
        var calls = 0;
        final mockHttp = MockClient((req) async {
          calls++;
          return http.Response(
            jsonEncode({'success': true, 'message': 'Tersimpan', 'data': {}}),
            201,
          );
        });
        final outbox = OutboxService(
          db: db,
          apiClient: ApiClient(client: mockHttp, tokenReader: tokenStore.read),
          connectivity: conn,
          enableWorkmanager: false,
        );

        await outbox.init();
        await outbox.enqueueOnly(
          kind: 'progress.create',
          label: 'Progress offline',
          method: 'POST',
          path: '/projects/1/progress',
          payload: {'progress': 25},
        );

        conn.setOnline(true);
        for (var i = 0; i < 20 && (await db.pendingOutbox()).isNotEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }

        expect(calls, 1);
        expect(await db.pendingOutbox(), isEmpty);
        await outbox.dispose();
      },
    );

    test(
      'marks item failed on 422 server validation error and keeps error message',
      () async {
        final conn = _FakeConnectivityService(false);
        var callCount = 0;

        final mockHttp = MockClient((req) async {
          callCount++;
          if (callCount == 1) {
            throw const SocketException('Temporary offline');
          }
          return http.Response(
            jsonEncode({
              'success': false,
              'message':
                  'Nilai progres harus lebih tinggi dari progres saat ini (80%).',
              'errors': {
                'progress': [
                  'Nilai progres harus lebih tinggi dari progres saat ini (80%).',
                ],
              },
            }),
            422,
          );
        });

        final outbox = OutboxService(
          db: db,
          apiClient: ApiClient(client: mockHttp, tokenReader: tokenStore.read),
          connectivity: conn,
          enableWorkmanager: false,
        );

        await outbox.enqueueOnly(
          kind: 'progress.create',
          label: 'Progres 60% — Proyek B',
          method: 'POST',
          path: '/projects/2/progress',
          payload: {'progress': 60, 'notes': 'Cor kolom'},
        );

        // Saat sinkron: panggilan pertama gagal socket -> masih pending, panggilan kedua 422 -> failed
        conn.onlineState = true;
        final firstAttempt = await outbox.flushPending();
        expect(firstAttempt.hasRetryableError, isTrue);
        expect((await db.pendingOutbox()).length, 1);

        final secondAttempt = await outbox.flushPending();
        expect(secondAttempt.failedCount, 1);
        final rows = await db.allOutbox();
        expect(rows.single.status, 'failed');
        expect(rows.single.lastError, contains('80%'));
      },
    );
  });

  group('Dashboard role parity & per-user API cache fallback', () {
    test(
      'formats Indonesian full date cleanly and parses role-scoped API payloads',
      () {
        expect(
          AppFormatters.dateFullWithDay(DateTime(2026, 11, 28)),
          'Sabtu, 28 November 2026',
        );

        final logistikModel = DashboardModel.fromApiMap({
          'header_subtitle': 'Ringkasan kondisi proyek, dan logistik & aset.',
          'capabilities': {
            'can_view_projects': true,
            'can_view_finance': false,
            'can_view_materials': true,
            'can_view_material_requests': true,
            'can_view_equipments': true,
          },
          'widgets': {
            'projects_progress': true,
            'budget_status': false,
            'logistics_overview': true,
            'activities': false,
          },
          'stats': {
            'active_projects': 3,
            'finished_projects': 1,
            'planning_projects': 0,
            'pending_material_requests_count': 4,
            'available_equipments_count': 7,
            'borrowed_equipments_count': 2,
            'unread_notifications_count': 1,
          },
          'operational_stats': {
            'mr_pending': 4,
            'mr_approved': 2,
            'warehouse_total': 25,
            'warehouse_low_stock': 3,
            'equip_available': 7,
            'equip_borrowed': 2,
          },
          'logistics_overview': {
            'recent_requests': [
              {
                'id': 10,
                'material_name': 'Semen Portland',
                'material_unit': 'sak',
                'quantity': 50,
                'status': 'pending',
                'project_name': 'Proyek Jalan',
              },
            ],
            'low_stock_items': [
              {
                'id': 3,
                'name': 'Besi Beton 10mm',
                'stock': 4,
                'minimum_stock': 12,
                'unit': 'batang',
              },
            ],
            'borrowed_equipments': [
              {
                'id': 8,
                'name': 'Molen Beton',
                'code': 'EQ-08',
                'project_name': 'Proyek Jalan',
                'borrowed_at': '28 Nov, 09:00',
              },
            ],
          },
        });

        expect(logistikModel.totalBudgetValue, isNull);
        expect(logistikModel.showWidget('logistics_overview'), isTrue);
        expect(logistikModel.showWidget('budget_status'), isFalse);
        expect(logistikModel.operationalStats.warehouseLowStock, 3);
        expect(
          logistikModel.logisticsOverview?.recentRequests.single.materialName,
          'Semen Portland',
        );
        expect(
          logistikModel.logisticsOverview?.lowStockItems.single.name,
          'Besi Beton 10mm',
        );
        expect(
          logistikModel.logisticsOverview?.borrowedEquipments.single.code,
          'EQ-08',
        );

        expect(
          DashboardModel.friendlyCategoryLabel('Biaya Operasional & Termin'),
          'Biaya Operasional',
        );
        expect(
          DashboardModel.friendlyCategoryLabel('Keperluan Lainnya'),
          'Biaya Tambahan',
        );
        expect(DashboardModel.friendlyCategoryLabel(null), 'Biaya Umum');
      },
    );

    test(
      'caches API dashboard per user and falls back cleanly when server is offline',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final services = AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('token-cache-test'),
          connectivity: _FakeConnectivityService(true),
        );

        final fakeRemote = _FakeDashboardRemoteDataSource();
        final repo = DashboardRepositoryImpl(remoteDataSource: fakeRemote);

        const ownerUser = AuthenticationModel(
          id: 1,
          name: 'Owner Utama',
          username: 'owner',
          role: 'owner',
          roleLabel: 'Pemilik Sistem (Owner)',
          isOwner: true,
          token: 'tok-owner',
        );
        const logistikUser = AuthenticationModel(
          id: 6,
          name: 'Staff Logistik',
          username: 'logistik',
          role: 'logistik',
          roleLabel: 'Staf Logistik & Gudang',
          isOwner: false,
          token: 'tok-logistik',
          permissions: ['dashboard.view', 'materials.view'],
        );

        services.currentUserNotifier.value = ownerUser;
        fakeRemote.nextResponse = {
          'capabilities': {'can_view_finance': true, 'can_view_projects': true},
          'widgets': {'budget_status': true},
          'stats': {
            'active_projects': 5,
            'finished_projects': 2,
            'planning_projects': 1,
            'total_budget': 900000000,
            'total_spent': 300000000,
            'total_remaining_budget': 600000000,
          },
        };

        final liveRes = await repo.getDashboardSummary();
        expect(liveRes.isRight(), isTrue);
        final liveSummary = liveRes.getOrElse(
          (_) => throw StateError('expected right'),
        );
        expect(liveSummary.isFromCache, isFalse);
        expect(liveSummary.activeProjects, 5);
        expect(liveSummary.totalBudgetValue, 900000000);

        // Saat server API belum terhubung / down -> fallback ke data API tersimpan untuk owner
        fakeRemote.nextError = const ApiException(
          'Server tidak merespons (503).',
          statusCode: 503,
        );
        final cachedFallback = await repo.getDashboardSummary();
        expect(cachedFallback.isRight(), isTrue);
        final fallbackSummary = cachedFallback.getOrElse(
          (_) => throw StateError('expected fallback cache'),
        );
        expect(fallbackSummary.isFromCache, isTrue);
        expect(fallbackSummary.fetchedAt, isNotNull);
        expect(fallbackSummary.cacheReason, 'Server tidak merespons (503).');
        expect(fallbackSummary.activeProjects, 5);

        // Pindah ke user logistik -> tidak boleh membaca cache milik owner
        services.currentUserNotifier.value = logistikUser;
        expect(await repo.readCached(), isNull);

        final logistikOfflineNoCache = await repo.getDashboardSummary();
        expect(logistikOfflineNoCache.isLeft(), isTrue);

        // 401 tidak boleh disamarkan oleh cache
        services.currentUserNotifier.value = ownerUser;
        fakeRemote.nextError = const ApiException(
          'Token expired',
          statusCode: 401,
        );
        final unauthorizedRes = await repo.getDashboardSummary();
        expect(unauthorizedRes.isLeft(), isTrue);
      },
    );
  });

  group('Regression fixes: helpers, outbox guard, offline caches & billing stats', () {
    test(
      'parseFlexibleAmount, toIsoDateOnly, safeDropdownValue and sanitizeDownloadFilename handle edge cases',
      () {
        expect(parseFlexibleAmount('Rp 1.500.000,50'), 1500000.5);
        expect(parseFlexibleAmount('1,500,000.50'), 1500000.5);
        expect(parseFlexibleAmount('1.500'), 1500.0);
        expect(parseFlexibleAmount('2500.75'), 2500.75);
        expect(parseFlexibleAmount('invalid'), 0.0);

        expect(toIsoDateOnly('2026-11-28T14:30:00Z'), '2026-11-28');
        expect(toIsoDateOnly('  ', fallback: '2026-01-01'), '2026-01-01');

        expect(safeDropdownValue<int>(99, [1, 2], fallback: 2), 2);
        expect(safeDropdownValue<int>(99, const <int>[]), isNull);

        final sanitized = sanitizeDownloadFilename('INV/2026/001?');
        expect(sanitized.contains('/'), isFalse);
        expect(sanitized.endsWith('.bin'), isTrue);
        expect(
          sanitizeDownloadFilename(
            '///',
            defaultBase: 'doc',
            fallbackExtension: 'pdf',
          ),
          startsWith('doc_'),
        );
      },
    );

    test(
      'OutboxService skips flush when canSync returns false (logged out)',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final conn = _FakeConnectivityService(true);
        var allowSync = false;
        var httpCalls = 0;

        final outbox = OutboxService(
          db: db,
          apiClient: ApiClient(
            client: MockClient((_) async {
              httpCalls++;
              return http.Response(jsonEncode({'success': true}), 200);
            }),
            tokenReader: () async => allowSync ? 'tok-123' : null,
          ),
          connectivity: conn,
          enableWorkmanager: false,
          canSync: () async => allowSync,
        );

        await outbox.enqueueOnly(
          kind: 'progress.create',
          label: 'Test item',
          method: 'POST',
          path: '/projects/1/progress',
          payload: {'progress': 10},
        );

        final loggedOutRes = await outbox.flushPending();
        expect(loggedOutRes.syncedCount, 0);
        expect(httpCalls, 0);
        expect((await db.pendingOutbox()).length, 1);

        allowSync = true;
        final loggedInRes = await outbox.flushPending();
        expect(loggedInRes.syncedCount, 1);
        expect(httpCalls, 1);
        expect(await db.pendingOutbox(), isEmpty);
      },
    );

    test(
      'MaterialRequestsRepository writes cache on status=all and filters offline fallback',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        var failNetwork = false;

        final mockHttp = MockClient((req) async {
          if (failNetwork) {
            throw const SocketException('Offline');
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 1,
                  'project_id': 10,
                  'project_name': 'Proyek Alpha',
                  'material_name': 'Semen Tiga Roda',
                  'material_unit': 'Sak',
                  'quantity': 20,
                  'price_per_unit': 60000,
                  'total_price': 1200000,
                  'status': 'pending',
                  'has_purchase_nota': false,
                },
                {
                  'id': 2,
                  'project_id': 11,
                  'project_name': 'Proyek Beta',
                  'material_name': 'Besi 10mm',
                  'material_unit': 'Batang',
                  'quantity': 15,
                  'price_per_unit': 80000,
                  'total_price': 1200000,
                  'status': 'approved',
                  'has_purchase_nota': false,
                },
              ],
              'meta': {
                'stats': {'pending': 1, 'approved': 1},
              },
            }),
            200,
          );
        });

        AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok'),
          connectivity: _FakeConnectivityService(true),
          httpClient: mockHttp,
        );

        final repo = MaterialRequestsRepository();
        final onlineRes = await repo.fetchRequests(status: 'all');
        expect(onlineRes.requests.length, 2);
        expect(onlineRes.fromCache, isFalse);

        failNetwork = true;
        final offlineAll = await repo.fetchRequests(status: 'all');
        expect(offlineAll.fromCache, isTrue);
        expect(offlineAll.requests.length, 2);

        final offlineNeedsNota = await repo.fetchRequests(
          status: 'needs_nota',
          search: 'besi',
        );
        expect(offlineNeedsNota.fromCache, isTrue);
        expect(offlineNeedsNota.requests.single.id, 2);
      },
    );

    test(
      'MaterialsRepository offline cache filters safe/low/out/search and transaction type',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        var failNetwork = false;

        final mockHttp = MockClient((req) async {
          if (failNetwork) {
            return http.Response(jsonEncode({'message': 'Down'}), 503);
          }
          if (req.url.path.endsWith('/materials/transactions')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'id': 1,
                    'material_id': 1,
                    'material_name': 'Semen',
                    'material_unit': 'Sak',
                    'type': 'in',
                    'quantity': 10,
                    'transaction_date': '2026-11-28',
                  },
                  {
                    'id': 2,
                    'material_id': 1,
                    'material_name': 'Semen',
                    'material_unit': 'Sak',
                    'type': 'out',
                    'quantity': 4,
                    'transaction_date': '2026-11-28',
                  },
                ],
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
                  'name': 'Semen Aman',
                  'stock': 25,
                  'minimum_stock': 10,
                  'unit': 'Sak',
                  'price_per_unit': 60000,
                },
                {
                  'id': 2,
                  'name': 'Paku Menipis',
                  'stock': 3,
                  'minimum_stock': 5,
                  'unit': 'Kg',
                  'price_per_unit': 20000,
                },
                {
                  'id': 3,
                  'name': 'Pasir Habis',
                  'stock': 0,
                  'minimum_stock': 5,
                  'unit': 'M3',
                  'price_per_unit': 250000,
                },
              ],
              'meta': {
                'known_units': ['Sak', 'Kg', 'M3'],
                'stats': {'total': 3},
              },
            }),
            200,
          );
        });

        AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok'),
          connectivity: _FakeConnectivityService(true),
          httpClient: mockHttp,
        );

        final repo = MaterialsRepository();
        await repo.fetchCatalog();
        await repo.fetchTransactions();

        failNetwork = true;
        final safeOnly = await repo.fetchCatalog(stockStatus: 'safe');
        final lowOnly = await repo.fetchCatalog(stockStatus: 'low');
        final outOnly = await repo.fetchCatalog(stockStatus: 'out');
        final searchSemen = await repo.fetchCatalog(search: 'semen');
        final txOut = await repo.fetchTransactions(type: 'out');

        expect(safeOnly.fromCache, isTrue);
        expect(safeOnly.materials.map((m) => m.id), [1]);
        expect(lowOnly.materials.map((m) => m.id), [2]);
        expect(outOnly.materials.map((m) => m.id), [3]);
        expect(searchSemen.materials.map((m) => m.id), [1]);
        expect(txOut.map((t) => t.id), [2]);
      },
    );

    test(
      'CompanyDocumentStats maps paid/unpaid/total aliases and computes billing nominal totals when omitted',
      () async {
        final mapped = CompanyDocumentStats.fromJson({
          'total': 5,
          'paid': 2,
          'unpaid': 3,
        });
        expect(mapped.totalCount, 5);
        expect(mapped.paidCount, 2);
        expect(mapped.unpaidCount, 3);

        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final mockHttp = MockClient((_) async {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 1,
                  'document_type': 'invoice',
                  'type_label': 'Invoice',
                  'document_number': 'INV-01',
                  'recipient_name': 'Klien A',
                  'total_amount': 1000000,
                  'status': 'paid',
                  'is_revoked': false,
                },
                {
                  'id': 2,
                  'document_type': 'receipt',
                  'type_label': 'Kwitansi',
                  'document_number': 'KWT-02',
                  'recipient_name': 'Klien B',
                  'total_amount': 400000,
                  'status': 'unpaid',
                  'is_revoked': false,
                },
                {
                  'id': 3,
                  'document_type': 'invoice',
                  'type_label': 'Invoice',
                  'document_number': 'INV-03',
                  'recipient_name': 'Klien C',
                  'total_amount': 999999,
                  'status': 'unpaid',
                  'is_revoked': true,
                },
                {
                  'id': 4,
                  'document_type': 'spk',
                  'type_label': 'SPK',
                  'document_number': 'SPK-04',
                  'recipient_name': 'Mandor D',
                  'total_amount': 5000000,
                  'status': 'paid',
                  'is_revoked': false,
                },
              ],
              'meta': {
                'stats': {'total': 4, 'paid': 1, 'unpaid': 1},
              },
            }),
            200,
          );
        });

        AppServices.initForTesting(
          db: db,
          tokenStore: MemoryTokenStore('tok'),
          connectivity: _FakeConnectivityService(true),
          httpClient: mockHttp,
        );

        final res = await InvoicesRepository().fetchInvoices();
        expect(res.stats.totalCount, 4);
        expect(res.stats.totalAmount, 1400000);
        expect(res.stats.paidAmount, 1000000);
        expect(res.stats.unpaidAmount, 400000);
      },
    );

    test(
      'RupiahInputFormatter & IndonesianDateInputFormatter enforce digits and format accurately',
      () {
        const rupiahFmt = RupiahInputFormatter();
        final r1 = rupiahFmt.formatEditUpdate(
          const TextEditingValue(text: '250000'),
          const TextEditingValue(
            text: '250000000',
            selection: TextSelection.collapsed(offset: 9),
          ),
        );
        expect(r1.text, '250.000.000');

        final rNoLetters = rupiahFmt.formatEditUpdate(
          const TextEditingValue(text: '1.000'),
          const TextEditingValue(
            text: '1.000abc',
            selection: TextSelection.collapsed(offset: 8),
          ),
        );
        expect(rNoLetters.text, '1.000');

        final rLeadingZero = rupiahFmt.formatEditUpdate(
          const TextEditingValue(text: '0'),
          const TextEditingValue(
            text: '05000',
            selection: TextSelection.collapsed(offset: 5),
          ),
        );
        expect(rLeadingZero.text, '5.000');

        const dateFmt = IndonesianDateInputFormatter();
        final d1 = dateFmt.formatEditUpdate(
          TextEditingValue.empty,
          const TextEditingValue(
            text: '28abc11xyz2026',
            selection: TextSelection.collapsed(offset: 14),
          ),
        );
        expect(d1.text, '28/11/2026');

        final dRejectLetter = dateFmt.formatEditUpdate(
          const TextEditingValue(
            text: '28/11',
            selection: TextSelection.collapsed(offset: 5),
          ),
          const TextEditingValue(
            text: '28/11a',
            selection: TextSelection.collapsed(offset: 6),
          ),
        );
        expect(dRejectLetter.text, '28/11');

        final dBackspaceSlash = dateFmt.formatEditUpdate(
          const TextEditingValue(
            text: '28/11/2026',
            selection: TextSelection.collapsed(offset: 3),
          ),
          const TextEditingValue(
            text: '2811/2026',
            selection: TextSelection.collapsed(offset: 2),
          ),
        );
        expect(dBackspaceSlash.text, '21/12/026');

        expect(
          AppFormatters.parseIndoDate('28/11/2026'),
          DateTime(2026, 11, 28),
        );
        expect(AppFormatters.parseIndoDate('31/02/2026'), isNull);
        expect(
          AppFormatters.isoToIndoDate('2026-01-15T10:00:00Z'),
          '15/01/2026',
        );
        expect(
          AppFormatters.formatIsoDate(DateTime(2026, 11, 28)),
          '2026-11-28',
        );
        expect(AppFormatters.digitsOnlyInt('Rp 250.000.000'), 250000000);
      },
    );
  });
}
