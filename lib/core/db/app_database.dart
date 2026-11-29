import 'dart:convert';

import 'package:drift/drift.dart';

import 'app_database_platform.dart';

part 'app_database.g.dart';

/// Cache JSON per sumber data untuk pola stale-while-revalidate.
class CacheEntries extends Table {
  TextColumn get key => text()();
  TextColumn get json => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Antrean sinkronisasi offline -> server untuk laporan lapangan & pengajuan material.
class OutboxItems extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// `progress.create`, `material_request.create`, `survey.draft`, `survey.submit`.
  TextColumn get kind => text()();

  /// Label ringkas yang ditampilkan kepada user pada halaman Antrean Sinkronisasi.
  TextColumn get label => text()();

  TextColumn get method => text()();
  TextColumn get path => text()();
  TextColumn get payloadJson => text().withDefault(const Constant('{}'))();

  /// Array JSON `[{"field": "...", "path": "...", "filename": "..."}]`.
  TextColumn get filesJson => text().withDefault(const Constant('[]'))();

  /// `pending` | `syncing` | `failed`.
  TextColumn get status => text().withDefault(const Constant('pending'))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
}

@DriftDatabase(tables: [CacheEntries, OutboxItems])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  factory AppDatabase.open() => createPlatformDatabase();

  @override
  int get schemaVersion => 1;

  // ── Cache Helpers ──

  Future<Map<String, dynamic>?> readCacheMap(String key) async {
    final row = await (select(cacheEntries)..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    if (row == null) return null;
    try {
      final decoded = jsonDecode(row.json);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  Future<List<dynamic>?> readCacheList(String key) async {
    final row = await (select(cacheEntries)..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    if (row == null) return null;
    try {
      final decoded = jsonDecode(row.json);
      return decoded is List<dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  Future<DateTime?> cacheFetchedAt(String key) async {
    final row = await (select(cacheEntries)..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.fetchedAt;
  }

  Future<void> writeCache(String key, Object value) {
    return into(cacheEntries).insertOnConflictUpdate(
      CacheEntriesCompanion.insert(
        key: key,
        json: jsonEncode(value),
        fetchedAt: DateTime.now(),
      ),
    );
  }

  Future<void> deleteCache(String key) =>
      (delete(cacheEntries)..where((t) => t.key.equals(key))).go();

  Future<void> clearCache() => delete(cacheEntries).go();

  // ── Outbox Helpers ──

  Future<int> enqueueOutbox({
    required String kind,
    required String label,
    required String method,
    required String path,
    Map<String, dynamic> payload = const {},
    List<Map<String, String>> files = const [],
  }) {
    return into(outboxItems).insert(
      OutboxItemsCompanion.insert(
        kind: kind,
        label: label,
        method: method.toUpperCase(),
        path: path,
        payloadJson: Value(jsonEncode(payload)),
        filesJson: Value(jsonEncode(files)),
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<List<OutboxItem>> pendingOutbox() {
    return (select(outboxItems)
          ..where((t) => t.status.equals('pending'))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
  }

  Future<List<OutboxItem>> allOutbox() {
    return (select(outboxItems)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
  }

  Stream<int> watchOutboxCount() {
    final count = outboxItems.id.count();
    return (selectOnly(outboxItems)..addColumns([count]))
        .watchSingle()
        .map((row) => row.read(count) ?? 0);
  }

  Stream<({int active, int failed})> watchOutboxCounts() {
    return watchOutbox().map((rows) {
      var active = 0;
      var failed = 0;
      for (final row in rows) {
        if (row.status == 'failed') {
          failed++;
        } else {
          active++;
        }
      }
      return (active: active, failed: failed);
    });
  }

  Stream<List<OutboxItem>> watchOutbox() {
    return (select(outboxItems)..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .watch();
  }

  Future<void> clearOutbox() => delete(outboxItems).go();

  Future<void> markOutboxSyncing(int id) {
    return (update(outboxItems)..where((t) => t.id.equals(id))).write(
      const OutboxItemsCompanion(status: Value('syncing')),
    );
  }

  Future<void> markOutboxPendingRetry(int id, String error) {
    return customUpdate(
      "UPDATE outbox_items SET status = 'pending', attempts = attempts + 1, last_error = ? WHERE id = ?",
      variables: [Variable<String>(error), Variable<int>(id)],
      updates: {outboxItems},
    );
  }

  Future<void> markOutboxFailed(int id, String error) {
    return customUpdate(
      "UPDATE outbox_items SET status = 'failed', attempts = attempts + 1, last_error = ? WHERE id = ?",
      variables: [Variable<String>(error), Variable<int>(id)],
      updates: {outboxItems},
    );
  }

  Future<void> resetStuckSyncing() {
    return (update(outboxItems)..where((t) => t.status.equals('syncing'))).write(
      const OutboxItemsCompanion(status: Value('pending')),
    );
  }

  Future<void> retryOutbox(int id) {
    return (update(outboxItems)..where((t) => t.id.equals(id))).write(
      const OutboxItemsCompanion(
        status: Value('pending'),
        lastError: Value(null),
      ),
    );
  }

  Future<void> deleteOutbox(int id) =>
      (delete(outboxItems)..where((t) => t.id.equals(id))).go();
}
