class EquipmentRentalEntity {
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

  const EquipmentRentalEntity({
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
}
