import '../../../../core/di/app_services.dart';

class ClientsLocalDataSource {
  static const _cacheKey = 'clients.list.all';

  const ClientsLocalDataSource();

  Future<void> cacheClients(Map<String, dynamic> data) =>
      AppServices.instance.db.writeCache(_cacheKey, data);

  Future<Map<String, dynamic>?> readCachedClients() =>
      AppServices.instance.db.readCacheMap(_cacheKey);
}
