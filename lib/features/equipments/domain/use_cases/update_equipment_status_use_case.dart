import '../repositories/equipments_repository_contract.dart';

class UpdateEquipmentStatusUseCase {
  final EquipmentsRepositoryContract _repository;

  const UpdateEquipmentStatusUseCase(this._repository);

  Future<String> call({
    required int id,
    required String status,
    int? currentProjectId,
    String? condition,
    double? dailyCost,
    String? notes,
    bool allowWithoutDp = false,
  }) {
    return _repository.updateStatus(
      id: id,
      status: status,
      currentProjectId: currentProjectId,
      condition: condition,
      dailyCost: dailyCost,
      notes: notes,
      allowWithoutDp: allowWithoutDp,
    );
  }
}
