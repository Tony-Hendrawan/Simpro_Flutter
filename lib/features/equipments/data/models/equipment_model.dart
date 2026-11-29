import '../../domain/entities/equipment_entity.dart';

class EquipmentRentalModel {
  final int id;
  final int equipmentId;
  final String equipmentName;
  final String equipmentCode;
  final String projectName;
  final String? borrowedAt;
  final String? returnedAt;
  final String returnStatus;
  final int daysBilled;
  final double dailyCostSnapshot;
  final double totalCost;
  final String? notes;

  const EquipmentRentalModel({
    required this.id,
    required this.equipmentId,
    required this.equipmentName,
    required this.equipmentCode,
    required this.projectName,
    this.borrowedAt,
    this.returnedAt,
    required this.returnStatus,
    this.daysBilled = 0,
    this.dailyCostSnapshot = 0,
    this.totalCost = 0,
    this.notes,
  });

  factory EquipmentRentalModel.fromJson(Map<String, dynamic> json) {
    return EquipmentRentalModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      equipmentId: (json['equipment_id'] as num?)?.toInt() ?? 0,
      equipmentName: json['equipment_name'] as String? ?? '-',
      equipmentCode: json['equipment_code'] as String? ?? '-',
      projectName: json['project_name'] as String? ?? '-',
      borrowedAt: json['borrowed_at'] as String?,
      returnedAt: json['returned_at'] as String?,
      returnStatus: json['return_status'] as String? ?? '',
      daysBilled: (json['days_billed'] as num?)?.toInt() ?? 0,
      dailyCostSnapshot:
          (json['daily_cost_snapshot'] as num?)?.toDouble() ?? 0.0,
      totalCost: (json['total_cost'] as num?)?.toDouble() ?? 0.0,
      notes: json['notes'] as String?,
    );
  }
}

class EquipmentModel extends EquipmentEntity {
  const EquipmentModel({
    required super.id,
    required super.code,
    required super.name,
    required super.status,
    required super.condition,
    required super.dailyCost,
    super.currentProjectId,
    super.projectName,
    super.projectLocation,
  });

  factory EquipmentModel.fromJson(Map<String, dynamic> json) {
    final project = json['project'] is Map
        ? Map<String, dynamic>.from(json['project'] as Map)
        : null;
    return EquipmentModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: json['code']?.toString() ?? '-',
      name: json['name']?.toString() ?? '-',
      status: json['status']?.toString() ?? 'tersedia',
      condition: json['condition']?.toString() ?? 'Baik',
      dailyCost: (json['daily_cost'] as num?)?.toDouble() ?? 0.0,
      currentProjectId: (json['current_project_id'] as num?)?.toInt(),
      projectName: project?['name']?.toString(),
      projectLocation: project?['project_code']?.toString(),
    );
  }
}
