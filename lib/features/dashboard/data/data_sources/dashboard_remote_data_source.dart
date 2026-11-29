import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/entities/dashboard_summary.dart';

class DashboardActivitiesPageData {
  final List<DashboardActivityItem> items;
  final int currentPage;
  final int lastPage;
  final bool hasMore;
  final List<String> targets;

  const DashboardActivitiesPageData({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.hasMore,
    required this.targets,
  });
}

class DashboardRemoteDataSource {
  const DashboardRemoteDataSource();

  Future<Map<String, dynamic>> fetchDashboardRaw() async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res = await AppServices.instance.apiClient.get('/dashboard');
    return res.dataMap;
  }

  Future<DashboardActivitiesPageData> fetchActivities({
    String search = '',
    String target = 'all',
    String sort = 'latest',
    String period = 'all',
    int page = 1,
    int perPage = 12,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res = await AppServices.instance.apiClient.get(
      '/dashboard/activities',
      query: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (target.trim().isNotEmpty && target != 'all') 'target': target,
        if (sort.trim().isNotEmpty) 'sort': sort,
        if (period.trim().isNotEmpty && period != 'all') 'period': period,
        'page': page,
        'per_page': perPage,
      },
    );
    final items = res.dataList
        .whereType<Map>()
        .map((e) => DashboardActivityItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final meta = res.meta ?? const <String, dynamic>{};
    final rawTargets = meta['targets'] is List ? meta['targets'] as List : const [];
    return DashboardActivitiesPageData(
      items: items,
      currentPage: (meta['current_page'] as num?)?.toInt() ?? page,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? page,
      hasMore: meta['has_more'] == true,
      targets: rawTargets.map((e) => '$e').where((e) => e.isNotEmpty).toList(),
    );
  }
}
