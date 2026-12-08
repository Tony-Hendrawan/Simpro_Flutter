import 'client_entity.dart';

class ClientsFetchResult {
  final List<ClientEntity> clients;
  final List<String> availableCategories;
  final bool fromCache;

  const ClientsFetchResult({
    required this.clients,
    this.availableCategories = const ['Klien', 'Vendor', 'Subkontraktor'],
    this.fromCache = false,
  });
}
