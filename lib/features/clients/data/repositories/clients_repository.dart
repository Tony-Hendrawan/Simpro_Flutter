import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../data_sources/clients_local_data_source.dart';
import '../data_sources/clients_remote_data_source.dart';
import '../models/client_model.dart';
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
      final res = await _remoteDataSource.fetchClients(
        search: search,
        category: category,
      );
      final list = res.dataList
          .whereType<Map>()
          .map((e) => ClientModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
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
          'items': res.dataList,
          'categories': cats,
        });
      }
      return ClientsFetchResult(clients: list, availableCategories: cats);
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

  Future<ClientModel> createClient(Map<String, dynamic> payload) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final path = '/clients';
    try {
      if (await services.connectivity.checkOnline()) {
        final res = await services.apiClient.post(path, body: payload);
        final model = ClientModel.fromJson(res.dataMap);
        await _upsertCached(model);
        return model;
      }
    } on ApiException catch (e) {
      if (!e.isRetryable) rethrow;
    }

    final localId = -DateTime.now().microsecondsSinceEpoch;
    final model = _localModel(localId, payload);
    await services.outbox.submitOrQueue(
      kind: 'client.create',
      entityType: 'client',
      operation: 'create',
      localEntityId: localId.toString(),
      label: 'Tambah klien ${model.name}',
      method: 'POST',
      path: path,
      payload: payload,
    );
    await _upsertCached(model);
    return model;
  }

  Future<ClientModel> updateClient(int id, Map<String, dynamic> payload) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final path = '/clients/$id';
    try {
      if (await services.connectivity.checkOnline()) {
        final res = await services.apiClient.put(path, body: payload);
        final model = ClientModel.fromJson(res.dataMap);
        await _upsertCached(model);
        return model;
      }
    } on ApiException catch (e) {
      if (!e.isRetryable) rethrow;
    }

    final model = _localModel(id, payload);
    await services.outbox.submitOrQueue(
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
      if (await services.connectivity.checkOnline()) {
        final res = await services.apiClient.delete(path);
        await _removeCached(id);
        return res.message;
      }
    } on ApiException catch (e) {
      if (!e.isRetryable) rethrow;
    }

    await services.outbox.submitOrQueue(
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

  ClientModel _localModel(int id, Map<String, dynamic> payload) {
    return ClientModel(
      id: id,
      name: payload['name']?.toString() ?? '',
      email: payload['email']?.toString() ?? '',
      phone: payload['phone']?.toString() ?? '',
      address: payload['address']?.toString() ?? '',
      category: payload['category']?.toString() ?? 'Klien',
      company: payload['company']?.toString() ?? '',
      notes: payload['notes']?.toString() ?? '',
    );
  }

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
