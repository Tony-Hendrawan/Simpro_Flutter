import 'dart:async';

import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../data_sources/clients_local_data_source.dart';
import '../data_sources/clients_remote_data_source.dart';
import '../models/client_model.dart';
import '../../domain/entities/client_entity.dart';
import '../../domain/entities/clients_fetch_result.dart';
import '../../domain/repositories/clients_repository_contract.dart';

class ClientsRepository implements ClientsRepositoryContract {
  final ClientsRemoteDataSource _remoteDataSource;
  final ClientsLocalDataSource _localDataSource;

  ClientsRepository({
    ClientsRemoteDataSource remoteDataSource = const ClientsRemoteDataSource(),
    ClientsLocalDataSource localDataSource = const ClientsLocalDataSource(),
  }) : _remoteDataSource = remoteDataSource,
       _localDataSource = localDataSource;

  @override
  Future<ClientsFetchResult> fetchClients({
    String search = '',
    String category = '',
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final filtered = search.trim().isNotEmpty || category.trim().isNotEmpty;
    try {
      final online = await AppServices.instance.connectivity
          .checkOnline()
          .timeout(const Duration(seconds: 1), onTimeout: () => false);
      if (!online) {
        throw ApiException.network();
      }
      final res = await _remoteDataSource.fetchClients(
        search: search,
        category: category,
      );
      final list = res.dataList
          .whereType<Map>()
          .map((e) => ClientModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final pending = await _pendingCachedClients(list);
      final mergedList = [...pending, ...list];
      final rawCats =
          (res.meta?['available_categories'] as List?)
              ?.map((e) => '$e'.trim())
              .where((e) => e.isNotEmpty)
              .toList() ??
          const <String>[];
      final cats = rawCats.isNotEmpty
          ? rawCats
          : const ['Klien', 'Vendor', 'Subkontraktor'];
      if (!filtered) {
        await _localDataSource.cacheClients({
          'items': [...pending.map(_cacheMap), ...res.dataList],
          'categories': cats,
        });
      }
      return ClientsFetchResult(clients: mergedList, availableCategories: cats);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await _localDataSource.readCachedClients();
        if (cached != null) {
          var items = (cached['items'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => ClientModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          if (category.trim().isNotEmpty) {
            items = items
                .where(
                  (c) => c.category.toLowerCase() == category.toLowerCase(),
                )
                .toList();
          }
          if (search.trim().isNotEmpty) {
            final q = search.trim().toLowerCase();
            items = items
                .where(
                  (c) =>
                      c.name.toLowerCase().contains(q) ||
                      c.company.toLowerCase().contains(q) ||
                      c.email.toLowerCase().contains(q),
                )
                .toList();
          }
          final cats = (cached['categories'] as List? ?? const [])
              .map((e) => '$e')
              .toList();
          return ClientsFetchResult(
            clients: items,
            availableCategories: cats.isNotEmpty
                ? cats
                : const ['Klien', 'Vendor', 'Subkontraktor'],
            fromCache: true,
          );
        }
      }
      rethrow;
    }
  }

  /// Membuat klien secara optimistic-first.
  ///
  /// Model lokal dan outbox disimpan sebelum mencoba jaringan agar kartu
  /// langsung terlihat meskipun koneksi lambat, offline, atau API sedang gagal.
  /// Outbox kemudian mengirim data di latar belakang dan memberi tahu halaman
  /// melalui syncTickNotifier saat server sudah berhasil menerima data.
  Future<ClientModel> createClient(Map<String, dynamic> payload) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    const path = '/clients';
    final localId = -DateTime.now().microsecondsSinceEpoch;
    final model = _localModel(localId, payload, isPendingSync: true);

    // Cache lebih dahulu agar hasil submit tidak bergantung pada request API.
    await _upsertCached(model);
    await services.outbox.enqueueOnly(
      kind: 'client.create',
      entityType: 'client',
      operation: 'create',
      localEntityId: localId.toString(),
      label: 'Tambah klien ${model.name}',
      method: 'POST',
      path: path,
      payload: payload,
    );

    // Jangan menahan UI menunggu jaringan. Outbox menangani retry, expiry,
    // mapping ID server, dan status failed/conflict secara terpusat.
    unawaited(services.outbox.flushPending());
    return model;
  }

  Future<ClientModel> updateClient(int id, Map<String, dynamic> payload) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final path = '/clients/$id';
    try {
      final online = await services.connectivity.checkOnline().timeout(
        const Duration(seconds: 3),
        onTimeout: () => false,
      );
      if (online) {
        final res = await services.apiClient.put(path, body: payload);
        final model = ClientModel.fromJson(res.dataMap);
        await _upsertCached(model);
        return model;
      }
    } on ApiException catch (e) {
      if (!e.isRetryable) rethrow;
    }

    final model = _localModel(id, payload, isPendingSync: true);
    await services.outbox.enqueueOnly(
      kind: 'client.update',
      entityType: 'client',
      operation: 'update',
      serverEntityId: id.toString(),
      label: 'Perbarui klien ${model.name}',
      method: 'PUT',
      path: path,
      payload: payload,
    );
    await _upsertCached(model);
    return model;
  }

  Future<String> deleteClient(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final path = '/clients/$id';
    try {
      final online = await services.connectivity.checkOnline().timeout(
        const Duration(seconds: 3),
        onTimeout: () => false,
      );
      if (online) {
        final res = await services.apiClient.delete(path);
        await _removeCached(id);
        return res.message;
      }
    } on ApiException catch (e) {
      if (!e.isRetryable) rethrow;
    }

    await services.outbox.enqueueOnly(
      kind: 'client.delete',
      entityType: 'client',
      operation: 'delete',
      serverEntityId: id.toString(),
      label: 'Hapus klien',
      method: 'DELETE',
      path: path,
    );
    await _removeCached(id);
    return 'Penghapusan tersimpan di perangkat dan akan diproses saat internet tersedia.';
  }

  ClientModel _localModel(
    int id,
    Map<String, dynamic> payload, {
    bool isPendingSync = false,
  }) {
    return ClientModel(
      id: id,
      name: payload['name']?.toString() ?? '',
      email: payload['email']?.toString() ?? '',
      phone: payload['phone']?.toString() ?? '',
      address: payload['address']?.toString() ?? '',
      category: payload['category']?.toString() ?? 'Klien',
      company: payload['company']?.toString() ?? '',
      notes: payload['notes']?.toString() ?? '',
      isPendingSync: isPendingSync,
    );
  }

  Future<List<ClientModel>> _pendingCachedClients(
    List<ClientModel> serverClients,
  ) async {
    final cached = await _localDataSource.readCachedClients();
    final raw = cached?['items'] as List? ?? const [];
    final serverIds = serverClients.map((client) => client.id).toSet();
    final pending = <ClientModel>[];
    for (final item in raw.whereType<Map>()) {
      final client = ClientModel.fromJson(Map<String, dynamic>.from(item));
      if (!client.isPendingSync && client.id >= 0) continue;
      if (client.id >= 0 && serverIds.contains(client.id)) continue;
      if (client.id < 0 &&
          await AppServices.instance.db.resolveEntityId('${client.id}') !=
              null) {
        continue;
      }
      pending.add(client);
    }
    return pending;
  }

  Map<String, dynamic> _cacheMap(ClientEntity client) => {
    'id': client.id,
    'name': client.name,
    'email': client.email,
    'phone': client.phone,
    'address': client.address,
    'category': client.category,
    'company': client.company,
    'projects_count': client.projectsCount,
    'notes': client.notes,
    'is_pending_sync': client.isPendingSync,
  };

  Future<void> _upsertCached(ClientModel model) async {
    final cached = await _localDataSource.readCachedClients();
    final items = (cached?['items'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((e) => (e['id'] as num?)?.toInt() != model.id)
        .toList();
    items.add({
      'id': model.id,
      'name': model.name,
      'email': model.email,
      'phone': model.phone,
      'address': model.address,
      'category': model.category,
      'company': model.company,
      'projects_count': model.projectsCount,
      'notes': model.notes,
      'is_pending_sync': model.isPendingSync,
    });
    await _localDataSource.cacheClients({
      'items': items,
      'categories':
          cached?['categories'] ?? const ['Klien', 'Vendor', 'Subkontraktor'],
    });
  }

  Future<void> _removeCached(int id) async {
    final cached = await _localDataSource.readCachedClients();
    if (cached == null) return;
    final items = (cached['items'] as List? ?? const [])
        .whereType<Map>()
        .where((e) => (e['id'] as num?)?.toInt() != id)
        .toList();
    await _localDataSource.cacheClients({
      'items': items,
      'categories':
          cached['categories'] ?? const ['Klien', 'Vendor', 'Subkontraktor'],
    });
  }
}
