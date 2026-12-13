import 'material_entity.dart';

class MaterialsCatalogResult {
  final List<MaterialEntity> materials;
  final List<String> knownUnits;
  final Map<String, dynamic> stats;
  final bool fromCache;

  const MaterialsCatalogResult({
    required this.materials,
    this.knownUnits = const [],
    this.stats = const {},
    this.fromCache = false,
  });
}
