import 'dart:convert';

import 'package:drift/drift.dart';

import 'app_database_platform.dart';
import '../security/local_data_protector.dart';

part 'app_database.g.dart';

/// Cache JSON per sumber data untuk pola stale-while-revalidate.
class CacheEntries extends Table {
  TextColumn get key => text()();
  TextColumn get json => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {key};
}

class LocalEntities extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get entityType => text()();
  TextColumn get localId => text()();
  TextColumn get serverId => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('synced'))();
  TextColumn get payloadJson => text().withDefault(const Constant('{}'))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
}

class EntityIdMappings extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get entityType => text()();
  TextColumn get localId => text()();
  TextColumn get serverId => text()();
}

/// Antrean sinkronisasi offline -> server untuk laporan lapangan & pengajuan material.
class OutboxItems extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// `progress.create`, `material_request.create`, `survey.draft`, `survey.submit`.
  TextColumn get kind => text()();

  /// Metadata operasi agar antrean dapat diproses lintas modul dan lintas versi aplikasi.
  TextColumn get entityType => text().withDefault(const Constant('generic'))();
  TextColumn get operation => text().withDefault(const Constant('request'))();
  TextColumn get localEntityId => text().nullable()();
  TextColumn get serverEntityId => text().nullable()();
  IntColumn get dependsOn => integer().nullable()();
  IntColumn get priority => integer().withDefault(const Constant(100))();
  TextColumn get conflictPayload => text().nullable()();
  TextColumn get responsePayload => text().nullable()();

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
  DateTimeColumn get expiresAt => dateTime().nullable()();
  IntColumn get maxAttempts => integer().withDefault(const Constant(5))();
  DateTimeColumn get lastAttemptAt => dateTime().nullable()();
  TextColumn get terminalReason => text().nullable()();
}

@DriftDatabase(
  tables: [CacheEntries, OutboxItems, EntityIdMappings, LocalEntities],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  static final LocalDataProtector _dataProtector = LocalDataProtector();

  factory AppDatabase.open() => createPlatformDatabase();

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(outboxItems, outboxItems.entityType);
        await m.addColumn(outboxItems, outboxItems.operation);
        await m.addColumn(outboxItems, outboxItems.localEntityId);
        await m.addColumn(outboxItems, outboxItems.serverEntityId);
        await m.addColumn(outboxItems, outboxItems.dependsOn);
        await m.addColumn(outboxItems, outboxItems.priority);
        await m.addColumn(outboxItems, outboxItems.conflictPayload);
        await m.addColumn(outboxItems, outboxItems.responsePayload);
      }
      if (from < 3) {
        await m.createTable(entityIdMappings);
      }
      if (from < 4) {
        await m.createTable(localEntities);
      }
      if (from < 5) {
        await m.addColumn(outboxItems, outboxItems.expiresAt);
        await m.addColumn(outboxItems, outboxItems.maxAttempts);
        await m.addColumn(outboxItems, outboxItems.lastAttemptAt);
        await m.addColumn(outboxItems, outboxItems.terminalReason);
      }
    },
  );

  // ── Cache Helpers ──

  Future<Map<String, dynamic>?> readCacheMap(String key) async {
    final row = await (select(
      cacheEntries,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    if (row == null) return null;
    try {
      final decoded = await _dataProtector.decryptJson(row.json);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  Future<List<dynamic>?> readCacheList(String key) async {
    final row = await (select(
      cacheEntries,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    if (row == null) return null;
    try {
      final decoded = await _dataProtector.decryptJson(row.json);
      return decoded is List<dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  Future<DateTime?> cacheFetchedAt(String key) async {
    final row = await (select(
      cacheEntries,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.fetchedAt;
  }

  Future<void> writeCache(String key, Object value) async {
    final encrypted = await _dataProtector.encryptJson(value);
    await into(cacheEntries).insertOnConflictUpdate(
      CacheEntriesCompanion.insert(
        key: key,
        json: encrypted,
        fetchedAt: DateTime.now(),
      ),
    );
  }

  Future<void> deleteCache(String key) =>
      (delete(cacheEntries)..where((t) => t.key.equals(key))).go();

  Future<void> clearCache() => delete(cacheEntries).go();

  // ── Generic local entity projection ──

  Future<void> upsertLocalEntity({
    required String entityType,
    required String localId,
    String? serverId,
    required String status,
    required Map<String, dynamic> payload,
    String? lastError,
  }) async {
    final existing =
        await (select(localEntities)
              ..where((t) => t.entityType.equals(entityType))
              ..where((t) => t.localId.equals(localId)))
            .getSingleOrNull();
    final encryptedPayload = await _dataProtector.encryptJson(payload);
    final companion = LocalEntitiesCompanion(
      entityType: Value(entityType),
      localId: Value(localId),
      serverId: Value(serverId),
      status: Value(status),
      payloadJson: Value(encryptedPayload),
      lastError: Value(lastError),
      updatedAt: Value(DateTime.now()),
    );
    if (existing == null) {
      await into(localEntities).insert(companion);
    } else {
      await (update(
        localEntities,
      )..where((t) => t.id.equals(existing.id))).write(companion);
    }
  }

  Future<Map<String, dynamic>> decodeLocalEntityPayload(LocalEntity entity) async {
    final decoded = await _dataProtector.decryptJson(entity.payloadJson);
    return decoded is Map<String, dynamic> ? decoded : const {};
  }

  Future<List<LocalEntity>> localEntitiesByType(String entityType) {
    return (select(localEntities)
          ..where((t) => t.entityType.equals(entityType))
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
  }

  Future<LocalEntity?> localEntity(String entityType, String localId) {
    return (select(localEntities)
          ..where((t) => t.entityType.equals(entityType))
          ..where((t) => t.localId.equals(localId)))
        .getSingleOrNull();
  }

  // ── Local/server ID mapping ──

  Future<void> saveEntityIdMapping({
    required String entityType,
    required String localId,
    required String serverId,
  }) async {
    final existing =
        await (select(entityIdMappings)
              ..where((t) => t.entityType.equals(entityType))
              ..where((t) => t.localId.equals(localId)))
            .getSingleOrNull();
    if (existing == null) {
      await into(entityIdMappings).insert(
        EntityIdMappingsCompanion.insert(
          entityType: entityType,
          localId: localId,
          serverId: serverId,
        ),
      );
    } else {
      await (update(entityIdMappings)..where((t) => t.id.equals(existing.id)))
          .write(EntityIdMappingsCompanion(serverId: Value(serverId)));
    }
  }

  Future<String?> resolveEntityId(String localId) async {
    final row = await (select(
      entityIdMappings,
    )..where((t) => t.localId.equals(localId))).getSingleOrNull();
    return row?.serverId;
  }

  Future<List<EntityIdMapping>> allEntityIdMappings() =>
      select(entityIdMappings).get();

  // ── Outbox Helpers ──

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
  }) {
    return into(outboxItems).insert(
      OutboxItemsCompanion.insert(
        kind: kind,
        entityType: Value(entityType),
        operation: Value(operation),
        localEntityId: Value(localEntityId),
        serverEntityId: Value(serverEntityId),
        dependsOn: Value(dependsOn),
        priority: Value(priority),
        label: label,
        method: method.toUpperCase(),
        path: path,
        payloadJson: Value(jsonEncode(payload)),
        filesJson: Value(jsonEncode(files)),
        createdAt: DateTime.now(),
        expiresAt: Value(expiresAt ?? DateTime.now().add(const Duration(days: 7))),
        maxAttempts: Value(maxAttempts),
      ),
    );
  }

  Future<List<OutboxItem>> pendingOutbox() async {
    await expireOutbox();
    final rows =
        await (select(outboxItems)
              ..where((t) => t.status.equals('pending'))
              ..orderBy([
                (t) => OrderingTerm.asc(t.priority),
                (t) => OrderingTerm.asc(t.id),
              ]))
            .get();
    final existingIds = (await select(
      outboxItems,
    ).get()).map((row) => row.id).toSet();
    return rows
        .where(
          (row) =>
              row.dependsOn == null || !existingIds.contains(row.dependsOn),
        )
        .toList();
  }

  Future<List<OutboxItem>> allOutbox() {
    return (select(
      outboxItems,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
  }

  Stream<int> watchOutboxCount() {
    final count = outboxItems.id.count();
    return (selectOnly(
      outboxItems,
    )..addColumns([count])).watchSingle().map((row) => row.read(count) ?? 0);
  }

  Stream<({int active, int failed})> watchOutboxCounts() {
    return watchOutbox().map((rows) {
      var active = 0;
      var failed = 0;
      for (final row in rows) {
        if (row.status == 'failed' || row.status == 'conflict') {
          failed++;
        } else {
          active++;
        }
      }
      return (active: active, failed: failed);
    });
  }

  Stream<List<OutboxItem>> watchOutbox() {
    return (select(
      outboxItems,
    )..orderBy([(t) => OrderingTerm.asc(t.id)])).watch();
  }

  Future<void> clearOutbox() => delete(outboxItems).go();

  Future<List<OutboxItem>> expiredOutbox() {
    final now = DateTime.now();
    return (select(outboxItems)
          ..where((t) => t.status.isIn(['pending', 'failed']))
          ..where((t) => t.expiresAt.isSmallerThanValue(now)))
        .get();
  }

  Future<void> expireOutbox() async {
    await customUpdate(
      "UPDATE outbox_items SET status = 'expired', terminal_reason = ?, last_error = ? WHERE status IN ('pending', 'failed') AND expires_at IS NOT NULL AND expires_at < ?",
      variables: [
        const Variable<String>('expired'),
        const Variable<String>('Data kedaluwarsa dan tidak dikirim otomatis.'),
        Variable<DateTime>(DateTime.now()),
      ],
      updates: {outboxItems},
    );
  }

  Future<void> markOutboxSyncing(int id) {
    return (update(outboxItems)..where((t) => t.id.equals(id))).write(
      OutboxItemsCompanion(
        status: const Value('syncing'),
        lastAttemptAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> markOutboxPendingRetry(int id, String error) {
    return customUpdate(
      "UPDATE outbox_items SET status = CASE WHEN attempts + 1 >= max_attempts THEN 'failed' ELSE 'pending' END, attempts = attempts + 1, last_attempt_at = ?, terminal_reason = CASE WHEN attempts + 1 >= max_attempts THEN ? ELSE NULL END, last_error = ? WHERE id = ?",
      variables: [
        Variable<DateTime>(DateTime.now()),
        const Variable<String>('max_attempts'),
        Variable<String>(error),
        Variable<int>(id),
      ],
      updates: {outboxItems},
    );
  }

  Future<void> markOutboxFailed(int id, String error) {
    return customUpdate(
      "UPDATE outbox_items SET status = 'failed', attempts = attempts + 1, last_attempt_at = ?, terminal_reason = ?, last_error = ? WHERE id = ?",
      variables: [
        Variable<DateTime>(DateTime.now()),
        const Variable<String>('server_rejected'),
        Variable<String>(error),
        Variable<int>(id),
      ],
      updates: {outboxItems},
    );
  }

  Future<void> markOutboxConflict(int id, String error, {String? payload}) {
    return (update(outboxItems)..where((t) => t.id.equals(id))).write(
      OutboxItemsCompanion(
        status: const Value('conflict'),
        attempts: const Value.absent(),
        lastError: Value(error),
        lastAttemptAt: Value(DateTime.now()),
        terminalReason: const Value('conflict'),
        conflictPayload: Value(payload),
      ),
    );
  }

  Future<void> resetStuckSyncing() {
    return (update(outboxItems)..where((t) => t.status.equals('syncing')))
        .write(const OutboxItemsCompanion(status: Value('pending')));
  }

  Future<void> retryOutbox(int id) {
    return (update(outboxItems)..where((t) => t.id.equals(id))).write(
      OutboxItemsCompanion(
        status: const Value('pending'),
        attempts: const Value(0),
        lastError: const Value(null),
        lastAttemptAt: const Value(null),
        terminalReason: const Value(null),
        expiresAt: Value(DateTime.now().add(const Duration(days: 7))),
      ),
    );
  }

  Future<void> deleteOutbox(int id) =>
      (delete(outboxItems)..where((t) => t.id.equals(id))).go();
}
