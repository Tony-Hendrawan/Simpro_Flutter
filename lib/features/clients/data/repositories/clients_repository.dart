import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../models/client_model.dart';

class ClientsFetchResult {
  final List<ClientModel> clients;
  final List<String> availableCategories;
  final bool fromCache;

  const ClientsFetchResult({
    required this.clients,
    this.availableCategories = const ['Klien', 'Vendor', 'Subkontraktor'],
    this.fromCache = false,
  });
}

class ClientsRepository {
  static const _cacheKey = 'clients.list.all';

  Future<ClientsFetchResult> fetchClients({
    String search = '',
    String category = '',
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final filtered = search.trim().isNotEmpty || category.trim().isNotEmpty;
    try {
      final res = await services.apiClient.get(
        '/clients',
        query: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          if (category.trim().isNotEmpty) 'category': category.trim(),
          'per_page': 50,
        },
      );
      final list = res.dataList
          .whereType<Map>()
          .map((e) => ClientModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final rawCats = (res.meta?['available_categories'] as List?)
              ?.map((e) => '$e'.trim())
              .where((e) => e.isNotEmpty)
              .toList() ??
          const <String>[];
      final cats = rawCats.isNotEmpty
          ? rawCats
          : const ['Klien', 'Vendor', 'Subkontraktor'];
      if (!filtered) {
        await services.db.writeCache(_cacheKey, {
          'items': res.dataList,
          'categories': cats,
        });
      }
      return ClientsFetchResult(clients: list, availableCategories: cats);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheMap(_cacheKey);
        if (cached != null) {
          var items = (cached['items'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => ClientModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          if (category.trim().isNotEmpty) {
            items = items
                .where((c) => c.category.toLowerCase() == category.toLowerCase())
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
            availableCategories:
                cats.isNotEmpty ? cats : const ['Klien', 'Vendor', 'Subkontraktor'],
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
