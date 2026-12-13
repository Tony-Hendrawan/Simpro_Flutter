import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_database.dart';
import '../security/local_data_protector.dart';

AppDatabase createPlatformDatabase() => _WebAppDatabase();

class _NoopTransactionExecutor extends TransactionExecutor {
  @override
  SqlDialect get dialect => SqlDialect.sqlite;

  @override
  bool get supportsNestedTransactions => false;

  @override
  Future<bool> ensureOpen(QueryExecutorUser user) async => true;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    String statement,
    List<Object?> args,
  ) async => const [];

  @override
  Future<int> runInsert(String statement, List<Object?> args) async => 0;

  @override
  Future<int> runUpdate(String statement, List<Object?> args) async => 0;

  @override
  Future<int> runDelete(String statement, List<Object?> args) async => 0;

  @override
  Future<void> runCustom(String statement, [List<Object?>? args]) async {}

  @override
  Future<void> runBatched(BatchedStatements statements) async {}

  @override
  TransactionExecutor beginTransaction() => this;

  @override
  QueryExecutor beginExclusive() => this;

  @override
  Future<void> send() async {}

  @override
  Future<void> rollback() async {}
}

/// Implementasi penyimpanan lokal berbasis memori + browser storage untuk Flutter Web / Chrome.
class _WebAppDatabase extends AppDatabase {
  static const _cachePrefsKey = 'simpro_web_cache_entries';
  static const _outboxPrefsKey = 'simpro_web_outbox_items';
  static final _dataProtector = LocalDataProtector();

  final Map<String, ({String json, DateTime fetchedAt})> _cache = {};
  final List<OutboxItem> _outbox = [];
  final StreamController<List<OutboxItem>> _outboxCtrl =
      StreamController<List<OutboxItem>>.broadcast();
  int _nextOutboxId = 1;
  Future<void>? _loadFuture;

  _WebAppDatabase() : super(_NoopTransactionExecutor());

  Future<void> _ensureLoaded() {
    return _loadFuture ??= _hydrateFromPrefs();
  }

  Future<void> _hydrateFromPrefs() async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('WebAppDatabase init prefs gagal: $e');
      return;
    }

    try {
      final rawCache = prefs.getString(_cachePrefsKey);
      if (rawCache != null && rawCache.isNotEmpty) {
        final decoded = jsonDecode(rawCache);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            try {
              if (v is Map) {
                final fetched =
                    DateTime.tryParse('${v['fetchedAt'] ?? ''}') ??
                    DateTime.now();
                _cache['$k'] = (
                  json: '${v['json'] ?? 'null'}',
                  fetchedAt: fetched,
                );
              }
            } catch (e) {
              debugPrint('Skip cache entry rusak ($k): $e');
            }
          });
        }
      }
    } catch (e) {
      debugPrint('WebAppDatabase decode cache gagal: $e');
    }

    try {
      final rawOutbox = prefs.getString(_outboxPrefsKey);
      if (rawOutbox != null && rawOutbox.isNotEmpty) {
        final decoded = jsonDecode(rawOutbox);
        if (decoded is List) {
          for (final entry in decoded.whereType<Map>()) {
            try {
              final item = OutboxItem.fromJson(
                Map<String, dynamic>.from(entry),
              );
              _outbox.add(item);
              if (item.id >= _nextOutboxId) {
                _nextOutboxId = item.id + 1;
              }
            } catch (e) {
              debugPrint('Skip outbox entry korup: $e');
            }
          }
        }
      }
    } catch (e) {
      debugPrint('WebAppDatabase decode outbox gagal: $e');
    }
  }

  Future<void> _persistCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = _cache.map(
        (k, v) => MapEntry(k, {
          'json': v.json,
          'fetchedAt': v.fetchedAt.toIso8601String(),
        }),
      );
      await prefs.setString(_cachePrefsKey, jsonEncode(payload));
    } catch (e) {
      debugPrint('WebAppDatabase persist cache gagal: $e');
    }
  }

  Future<void> _persistOutbox() async {
    _emitOutbox();
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _outbox.map((e) => e.toJson()).toList();
      await prefs.setString(_outboxPrefsKey, jsonEncode(list));
    } catch (e) {
      debugPrint('WebAppDatabase persist outbox gagal: $e');
    }
  }

  void _emitOutbox() {
    if (!_outboxCtrl.isClosed) {
      _outboxCtrl.add(List.unmodifiable(_outbox));
    }
  }

  @override
  Future<Map<String, dynamic>?> readCacheMap(String key) async {
    await _ensureLoaded();
    final entry = _cache[key];
    if (entry == null) return null;
    try {
      final decoded = jsonDecode(entry.json);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  @override
  Future<List<dynamic>?> readCacheList(String key) async {
    await _ensureLoaded();
    final entry = _cache[key];
    if (entry == null) return null;
    try {
      final decoded = jsonDecode(entry.json);
      return decoded is List<dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  @override
  Future<DateTime?> cacheFetchedAt(String key) async {
    await _ensureLoaded();
    return _cache[key]?.fetchedAt;
  }

  @override
  Future<void> writeCache(String key, Object value) async {
    await _ensureLoaded();
    _cache[key] = (json: await _dataProtector.encryptJson(value), fetchedAt: DateTime.now());
    await _persistCache();
  }

  @override
  Future<void> deleteCache(String key) async {
    await _ensureLoaded();
    _cache.remove(key);
    await _persistCache();
  }

  @override
  Future<void> clearCache() async {
    await _ensureLoaded();
    _cache.clear();
    await _persistCache();
  }

  @override
  Future<int> enqueueOutbox({
    required String kind,
    required String label,
    required String method,
    required String path,
    Map<String, dynamic> payload = const {},
    List<Map<String, String>> files = const [],
    String entityType = 'generic',
    String operation = 'request',
    String? localEntityId,
    String? serverEntityId,
    int? dependsOn,
    int priority = 100,
    int maxAttempts = 5,
    DateTime? expiresAt,
  }) async {
    await _ensureLoaded();
    final id = _nextOutboxId++;
    _outbox.add(
      OutboxItem(
        id: id,
        kind: kind,
        entityType: entityType,
        operation: operation,
        localEntityId: localEntityId,
        serverEntityId: serverEntityId,
        dependsOn: dependsOn,
        priority: priority,
        conflictPayload: null,
        responsePayload: null,
        label: label,
        method: method.toUpperCase(),
        path: path,
        payloadJson: jsonEncode(payload),
        filesJson: jsonEncode(files),
        status: 'pending',
        attempts: 0,
        lastError: null,
        createdAt: DateTime.now(),
        expiresAt: expiresAt ?? DateTime.now().add(const Duration(days: 7)),
        maxAttempts: maxAttempts,
        lastAttemptAt: null,
        terminalReason: null,
      ),
    );
    await _persistOutbox();
    return id;
  }

  @override
  Future<List<OutboxItem>> pendingOutbox() async {
    await _ensureLoaded();
    final now = DateTime.now();
    var changed = false;
    for (var i = 0; i < _outbox.length; i++) {
      final item = _outbox[i];
      if ((item.status == 'pending' || item.status == 'failed') &&
          item.expiresAt != null && item.expiresAt!.isBefore(now)) {
        _outbox[i] = item.copyWith(
          status: 'expired',
          terminalReason: const Value('expired'),
          lastError: const Value('Data kedaluwarsa dan tidak dikirim otomatis.'),
        );
        changed = true;
      }
    }
    if (changed) await _persistOutbox();
    return _outbox.where((e) => e.status == 'pending').toList()
      ..sort((a, b) => a.id.compareTo(b.id));
  }

  @override
  Future<List<OutboxItem>> allOutbox() async {
    await _ensureLoaded();
    return List.of(_outbox)..sort((a, b) => a.id.compareTo(b.id));
  }

  @override
  Stream<int> watchOutboxCount() => watchOutbox().map((items) => items.length);

  @override
  Stream<List<OutboxItem>> watchOutbox() async* {
    await _ensureLoaded();
    yield List.unmodifiable(_outbox);
    yield* _outboxCtrl.stream;
  }

  void _updateOutbox(int id, OutboxItem Function(OutboxItem current) mapper) {
    final idx = _outbox.indexWhere((e) => e.id == id);
    if (idx != -1) {
      _outbox[idx] = mapper(_outbox[idx]);
    }
  }

  @override
  Future<void> markOutboxSyncing(int id) async {
    await _ensureLoaded();
    _updateOutbox(id, (e) => e.copyWith(status: 'syncing'));
    await _persistOutbox();
  }

  @override
  Future<void> markOutboxPendingRetry(int id, String error) async {
    await _ensureLoaded();
    _updateOutbox(
      id,
      (e) => e.copyWith(
        status: 'pending',
        attempts: e.attempts + 1,
        lastError: Value(error),
      ),
    );
    await _persistOutbox();
  }

  @override
  Future<void> markOutboxFailed(int id, String error) async {
    await _ensureLoaded();
    _updateOutbox(
      id,
      (e) => e.copyWith(
        status: 'failed',
        attempts: e.attempts + 1,
        lastError: Value(error),
      ),
    );
    await _persistOutbox();
  }

  @override
  Future<void> resetStuckSyncing() async {
    await _ensureLoaded();
    for (var i = 0; i < _outbox.length; i++) {
      if (_outbox[i].status == 'syncing') {
        _outbox[i] = _outbox[i].copyWith(status: 'pending');
      }
    }
    await _persistOutbox();
  }

  @override
  Future<void> retryOutbox(int id) async {
    await _ensureLoaded();
    _updateOutbox(
      id,
      (e) => e.copyWith(status: 'pending', lastError: const Value(null)),
    );
    await _persistOutbox();
  }

  @override
  Future<void> deleteOutbox(int id) async {
    await _ensureLoaded();
    _outbox.removeWhere((e) => e.id == id);
    await _persistOutbox();
  }

  @override
  Future<void> clearOutbox() async {
    await _ensureLoaded();
    _outbox.clear();
    await _persistOutbox();
  }

  @override
  Future<void> close() async {
    await _outboxCtrl.close();
  }
}
