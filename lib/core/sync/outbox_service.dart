import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../config/app_config.dart';
import '../db/app_database.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import '../network/connectivity_service.dart';
import '../notifications/local_notification_service.dart';
import '../platform/platform_io.dart';
import '../storage/token_store.dart';

const String _kOutboxOneOffUniqueName = 'simpro_outbox_oneoff';
const String _kOutboxPeriodicUniqueName = 'simpro_outbox_periodic';
const String kOutboxSyncTaskName = 'simpro.flushOutbox';

/// Entry point Workmanager untuk sinkronisasi latar belakang Android saat jaringan kembali.
@pragma('vm:entry-point')
void simproOutboxDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    await AppConfig.init();

    final db = AppDatabase.open();
    const tokenStore = SecureTokenStore();
    final token = await tokenStore.read();
    if (token == null || token.isEmpty) {
      await db.close();
      return true;
    }

    final apiClient = ApiClient(tokenReader: tokenStore.read);
    final connectivity = ConnectivityService();
    final service = OutboxService(
      db: db,
      apiClient: apiClient,
      connectivity: connectivity,
      enableWorkmanager: false,
    );

    try {
      final result = await service.flushPending();
      final localNotifs = LocalNotificationService(
        db: db,
        apiClient: apiClient,
        connectivity: connectivity,
        canCheck: () async => true,
        enableSystemNotifications: true,
      );
      await localNotifs.init(startForegroundPolling: false);
      await localNotifs.checkAndNotifyUnread();
      return !result.hasRetryableError;
    } catch (_) {
      return false;
    } finally {
      apiClient.close();
      await connectivity.dispose();
      await db.close();
    }
  });
}

class OutboxFlushResult {
  final int syncedCount;
  final int failedCount;
  final bool hasRetryableError;
  final bool unauthorized;

  const OutboxFlushResult({
    this.syncedCount = 0,
    this.failedCount = 0,
    this.hasRetryableError = false,
    this.unauthorized = false,
  });
}

enum EnqueueStatus { syncedImmediately, queuedOffline, rejectedByServer }

class EnqueueOutcome {
  final EnqueueStatus status;
  final String message;
  final int? statusCode;

  const EnqueueOutcome(this.status, this.message, {this.statusCode});

  bool get isPayloadTooLarge =>
      statusCode == 413 || ApiException.looksLikeTooLargeMessage(message);
}

/// Mengelola antrean sinkronisasi offline -> server dan sinkronisasi latar belakang.
class OutboxService {
  final AppDatabase db;
  final ApiClient apiClient;
  final ConnectivityService connectivity;
  final bool enableWorkmanager;
  final VoidCallback? onUnauthorized;
  final void Function(String kind)? onItemSynced;
  final Future<bool> Function()? canSync;

  final ValueNotifier<bool> isSyncing = ValueNotifier<bool>(false);
  StreamSubscription<bool>? _connSub;
  Future<OutboxFlushResult>? _activeFlush;
  bool _initialized = false;

  OutboxService({
    required this.db,
    required this.apiClient,
    required this.connectivity,
    this.enableWorkmanager = true,
    this.onUnauthorized,
    this.onItemSynced,
    this.canSync,
  });

  Stream<int> watchCount() => db.watchOutboxCount();
  Stream<({int active, int failed})> watchCounts() => db.watchOutboxCounts();
  Stream<List<OutboxItem>> watchItems() => db.watchOutbox();

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    await db.resetStuckSyncing();

    if (enableWorkmanager && !kIsWeb && isAndroidPlatform) {
      try {
        await Workmanager().initialize(simproOutboxDispatcher);
        await Workmanager().registerPeriodicTask(
          _kOutboxPeriodicUniqueName,
          kOutboxSyncTaskName,
          frequency: const Duration(minutes: 15),
          constraints: Constraints(networkType: NetworkType.connected),
          existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
          backoffPolicy: BackoffPolicy.exponential,
          backoffPolicyDelay: const Duration(minutes: 5),
        );
      } on MissingPluginException {
        // Abaikan saat test tanpa plugin Android.
      } catch (_) {}
    }

    _connSub = connectivity.onlineStream.listen((isOnline) {
      if (isOnline) {
        flushPending();
      }
    });

    if (await connectivity.checkOnline()) {
      unawaited(flushPending());
    }
  }

  /// Kirim request langsung jika online; simpan ke Outbox bila offline atau error jaringan/timeout.
  Future<EnqueueOutcome> submitOrQueue({
    required String kind,
    required String label,
    required String method,
    required String path,
    Map<String, dynamic> payload = const {},
    List<ApiFile> files = const [],
    String entityType = 'generic',
    String operation = 'request',
    String? localEntityId,
    String? serverEntityId,
    int? dependsOn,
    int priority = 100,
  }) async {
    final online = await connectivity.checkOnline();
    if (online) {
      try {
        final response = await apiClient.request(
          method,
          path,
          body: payload,
          files: files,
        );
        onItemSynced?.call(kind);
        return EnqueueOutcome(
          EnqueueStatus.syncedImmediately,
          response.message,
        );
      } on ApiException catch (e) {
        if (!e.isRetryable) {
          return EnqueueOutcome(
            EnqueueStatus.rejectedByServer,
            e.message,
            statusCode: e.statusCode,
          );
        }
        // Gangguan jaringan/timeout -> lanjut simpan ke Outbox agar tidak hilang.
      }
    }

    final persistedFiles = await _persistFilesForOutbox(files);
    await db.enqueueOutbox(
      kind: kind,
      label: label,
      method: method,
      path: path,
      payload: payload,
      files: persistedFiles.map((f) => f.toJson()).toList(),
      entityType: entityType,
      operation: operation,
      localEntityId: localEntityId,
      serverEntityId: serverEntityId,
      dependsOn: dependsOn,
      priority: priority,
    );
    final queuedLocalId = localEntityId ?? serverEntityId;
    if (queuedLocalId != null) {
      await db.upsertLocalEntity(
        entityType: entityType,
        localId: queuedLocalId,
        serverId: serverEntityId,
        status: 'pending',
        payload: payload,
      );
    }
    await _scheduleBackgroundSync();

    return const EnqueueOutcome(
      EnqueueStatus.queuedOffline,
      'Tersimpan di perangkat (offline). Data akan otomatis diunggah saat internet tersedia.',
    );
  }

  /// Simpan paksa ke antrean lokal (mis. saat mode offline dipilih atau draft lokal).
  Future<int> enqueueOnly({
    required String kind,
    required String label,
    required String method,
    required String path,
    Map<String, dynamic> payload = const {},
    List<ApiFile> files = const [],
    String entityType = 'generic',
    String operation = 'request',
    String? localEntityId,
    String? serverEntityId,
    int? dependsOn,
    int priority = 100,
  }) async {
    final persistedFiles = await _persistFilesForOutbox(files);
    final id = await db.enqueueOutbox(
      kind: kind,
      label: label,
      method: method,
      path: path,
      payload: payload,
      files: persistedFiles.map((f) => f.toJson()).toList(),
      entityType: entityType,
      operation: operation,
      localEntityId: localEntityId,
      serverEntityId: serverEntityId,
      dependsOn: dependsOn,
      priority: priority,
    );
    final queuedLocalId = localEntityId ?? serverEntityId;
    if (queuedLocalId != null) {
      await db.upsertLocalEntity(
        entityType: entityType,
        localId: queuedLocalId,
        serverId: serverEntityId,
        status: 'pending',
        payload: payload,
      );
    }
    await _scheduleBackgroundSync();
    return id;
  }

  Future<OutboxFlushResult> flushPending() {
    if (_activeFlush != null) return _activeFlush!;
    final completer = _runFlush().whenComplete(() {
      _activeFlush = null;
    });
    _activeFlush = completer;
    return completer;
  }

  Future<OutboxFlushResult> _runFlush() async {
    if (canSync != null && !(await canSync!())) {
      return const OutboxFlushResult();
    }
    isSyncing.value = true;
    var synced = 0;
    var failed = 0;
    var hasRetryable = false;
    var unauthorized = false;

    try {
      await db.resetStuckSyncing();
      final items = await db.pendingOutbox();
      if (items.isEmpty) {
        return const OutboxFlushResult();
      }

      if (!await connectivity.checkOnline()) {
        await _scheduleBackgroundSync();
        return const OutboxFlushResult(hasRetryableError: true);
      }

      for (final item in items) {
        await db.markOutboxSyncing(item.id);
        final payload = await _rewriteMappedIds(
          _decodePayload(item.payloadJson),
        );
        final files = _decodeFiles(item.filesJson);

        try {
          final response = await apiClient.request(
            item.method,
            item.path,
            body: payload,
            files: files,
            idempotencyKey: 'simpro-outbox-${item.id}',
          );
          await _recordServerMapping(item, response.dataMap);
          final localId = item.localEntityId ?? item.serverEntityId;
          if (localId != null) {
            await db.upsertLocalEntity(
              entityType: item.entityType,
              localId: localId,
              serverId: _findId(response.dataMap) ?? item.serverEntityId,
              status: item.operation == 'delete' ? 'deleted' : 'synced',
              payload: response.dataMap,
            );
          }
          await db.deleteOutbox(item.id);
          await _cleanupOutboxFiles(files);
          synced++;
          onItemSynced?.call(item.kind);
        } on ApiException catch (e) {
          if (e.isUnauthorized) {
            await db.markOutboxPendingRetry(item.id, e.message);
            unauthorized = true;
            hasRetryable = true;
            onUnauthorized?.call();
            break;
          }
          if (e.isRetryable) {
            await db.markOutboxPendingRetry(item.id, e.message);
            hasRetryable = true;
            break; // Tunggu koneksi stabil pada percobaan berikutnya
          }
          // Konflik server perlu ditinjau user, bukan diulang otomatis.
          if (e.statusCode == 409) {
            await db.markOutboxConflict(
              item.id,
              e.message,
              payload: item.payloadJson,
            );
          } else {
            // 422 / 403 / 404: tandai gagal agar user bisa koreksi.
            await db.markOutboxFailed(item.id, e.message);
          }
          final localId = item.localEntityId ?? item.serverEntityId;
          if (localId != null) {
            await db.upsertLocalEntity(
              entityType: item.entityType,
              localId: localId,
              serverId: item.serverEntityId,
              status: e.statusCode == 409 ? 'conflict' : 'failed',
              payload: payload,
              lastError: e.message,
            );
          }
          failed++;
        } catch (e) {
          await db.markOutboxPendingRetry(item.id, e.toString());
          hasRetryable = true;
          break;
        }
      }

      if (hasRetryable && !unauthorized) {
        await _scheduleBackgroundSync();
      }

      return OutboxFlushResult(
        syncedCount: synced,
        failedCount: failed,
        hasRetryableError: hasRetryable,
        unauthorized: unauthorized,
      );
    } finally {
      isSyncing.value = false;
    }
  }

  Future<void> retryItem(int id) async {
    await db.retryOutbox(id);
    await flushPending();
  }

  Future<void> discardItem(OutboxItem item) async {
    final files = _decodeFiles(item.filesJson);
    await db.deleteOutbox(item.id);
    await _cleanupOutboxFiles(files);
  }

  Future<Map<String, dynamic>> _rewriteMappedIds(
    Map<String, dynamic> payload,
  ) async {
    final mappings = await db.allEntityIdMappings();
    if (mappings.isEmpty) return payload;
    final values = <String, String>{
      for (final mapping in mappings) mapping.localId: mapping.serverId,
    };

    dynamic rewrite(dynamic value) {
      if (value is Map) {
        return value.map((key, child) => MapEntry(key, rewrite(child)));
      }
      if (value is List) return value.map(rewrite).toList();
      final mapped = values[value.toString()];
      if (mapped == null) return value;
      final number = int.tryParse(mapped);
      return value is num && number != null ? number : mapped;
    }

    return Map<String, dynamic>.from(rewrite(payload) as Map);
  }

  Future<void> _recordServerMapping(
    OutboxItem item,
    Map<String, dynamic> response,
  ) async {
    final localId = item.localEntityId;
    if (localId == null || localId.isEmpty) return;
    final serverId = _findId(response);
    if (serverId == null || serverId.isEmpty) return;
    await db.saveEntityIdMapping(
      entityType: item.entityType,
      localId: localId,
      serverId: serverId,
    );
  }

  String? _findId(Map<String, dynamic> value) {
    final direct = value['id'] ?? value['server_id'];
    if (direct != null) return direct.toString();
    final data = value['data'];
    if (data is Map) return _findId(Map<String, dynamic>.from(data));
    return null;
  }

  Future<void> _scheduleBackgroundSync() async {
    if (!enableWorkmanager || kIsWeb || !isAndroidPlatform) return;
    try {
      await Workmanager().registerOneOffTask(
        _kOutboxOneOffUniqueName,
        kOutboxSyncTaskName,
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingWorkPolicy.replace,
        backoffPolicy: BackoffPolicy.exponential,
        backoffPolicyDelay: const Duration(seconds: 30),
      );
    } on MissingPluginException {
      // Abaikan pada unit test.
    } catch (_) {}
  }

  Future<List<ApiFile>> _persistFilesForOutbox(List<ApiFile> files) async {
    if (files.isEmpty) return const [];
    final raw = files.map((f) => f.toJson()).toList();
    final persisted = await persistOutboxFilesPlatform(raw);
    return persisted.map(ApiFile.fromJson).toList();
  }

  Future<void> _cleanupOutboxFiles(List<ApiFile> files) async {
    if (files.isEmpty) return;
    await cleanupOutboxFilesPlatform(files.map((f) => f.toJson()).toList());
  }

  Map<String, dynamic> _decodePayload(String jsonStr) {
    try {
      final decoded = jsonDecode(jsonStr);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return const {};
    }
  }

  List<ApiFile> _decodeFiles(String jsonStr) {
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((m) => ApiFile.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> dispose() async {
    await _connSub?.cancel();
    isSyncing.dispose();
  }
}
