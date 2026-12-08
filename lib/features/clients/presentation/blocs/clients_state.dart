import 'package:equatable/equatable.dart';

import '../../domain/entities/client_entity.dart';

class ClientsState extends Equatable {
  final List<ClientEntity> clients;
  final List<String> categories;
  final bool loading;
  final bool fromCache;
  final String? error;

  const ClientsState({
    this.clients = const [],
    this.categories = const ['Klien', 'Vendor', 'Subkontraktor'],
    this.loading = true,
    this.fromCache = false,
    this.error,
  });

  @override
  List<Object?> get props => [clients, categories, loading, fromCache, error];
}
