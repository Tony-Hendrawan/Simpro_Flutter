import '../../../../core/di/app_services.dart';

class ProgressLocalDataSource {
  const ProgressLocalDataSource();

  static const _cacheKey = 'progress.list.all';

  Future<void> cacheReports(List<dynamic> reports) async {
    await AppServices.instance.db.writeCache(_cacheKey, reports);
  }

  Future<List<dynamic>?> readCachedReports() async {
    return AppServices.instance.db.readCacheList(_cacheKey);
  }
}
