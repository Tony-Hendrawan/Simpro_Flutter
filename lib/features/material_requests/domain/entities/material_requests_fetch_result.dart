import 'material_request_entity.dart';

class MaterialRequestsFetchResult {
  final List<MaterialRequestEntity> requests;
  final Map<String, dynamic> stats;
  final bool fromCache;

  const MaterialRequestsFetchResult({
    required this.requests,
    this.stats = const {},
    this.fromCache = false,
  });
}
