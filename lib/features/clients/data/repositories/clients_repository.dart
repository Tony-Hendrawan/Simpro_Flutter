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
    final res = await AppServices.instance.apiClient.post(
      '/clients',
      body: payload,
    );
    return ClientModel.fromJson(res.dataMap);
  }

  Future<ClientModel> updateClient(int id, Map<String, dynamic> payload) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res = await AppServices.instance.apiClient.put(
      '/clients/$id',
      body: payload,
    );
    return ClientModel.fromJson(res.dataMap);
  }

  Future<String> deleteClient(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res = await AppServices.instance.apiClient.delete('/clients/$id');
    return res.message;
  }
}
