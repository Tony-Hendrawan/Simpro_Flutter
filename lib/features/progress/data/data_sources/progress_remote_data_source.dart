import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';

class ProgressRemoteDataSource {
  const ProgressRemoteDataSource();

  Future<List<dynamic>> fetchReports({
    int? projectId,
    String search = '',
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final response = await AppServices.instance.apiClient.get(
      '/progress',
      query: {
        'project_id': ?projectId,
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'per_page': 30,
      },
    );
    return response.dataList;
  }
}
