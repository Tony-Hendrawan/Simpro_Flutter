import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';

class ClientsRemoteDataSource {
  const ClientsRemoteDataSource();

  Future<ApiResponse> fetchClients({
    String search = '',
    String category = '',
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    return AppServices.instance.apiClient.get(
      '/clients',
      query: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (category.trim().isNotEmpty) 'category': category.trim(),
        'per_page': 50,
      },
    );
  }
}
