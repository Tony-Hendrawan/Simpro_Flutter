import '../entities/clients_fetch_result.dart';
import '../repositories/clients_repository_contract.dart';

class GetClientsUseCase {
  final ClientsRepositoryContract repository;

  const GetClientsUseCase(this.repository);

  Future<ClientsFetchResult> call({String search = '', String category = ''}) {
    return repository.fetchClients(search: search, category: category);
  }
}
