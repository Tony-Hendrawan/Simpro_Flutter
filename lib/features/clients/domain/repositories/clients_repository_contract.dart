import '../entities/clients_fetch_result.dart';

abstract interface class ClientsRepositoryContract {
  Future<ClientsFetchResult> fetchClients({
    String search = '',
    String category = '',
  });
}
