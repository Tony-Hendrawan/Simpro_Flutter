import 'equipment_entity.dart';

class EquipmentsFetchResult {
  final List<EquipmentEntity> equipments;
  final Map<String, dynamic> stats;
  final bool fromCache;

  const EquipmentsFetchResult({
    required this.equipments,
    this.stats = const {},
    this.fromCache = false,
  });
}
