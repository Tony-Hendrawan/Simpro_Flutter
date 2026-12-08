import 'package:equatable/equatable.dart';

import '../../domain/entities/material_request_entity.dart';

class MaterialRequestsState extends Equatable {
  final List<MaterialRequestEntity> requests;
  final bool loading;
  final bool fromCache;
  final String? error;

  const MaterialRequestsState({
    this.requests = const [],
    this.loading = true,
    this.fromCache = false,
    this.error,
  });

  @override
  List<Object?> get props => [requests, loading, fromCache, error];
}
