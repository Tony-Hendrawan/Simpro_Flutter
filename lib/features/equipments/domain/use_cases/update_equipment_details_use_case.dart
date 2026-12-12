import '../repositories/equipments_repository_contract.dart';

class UpdateEquipmentDetailsUseCase {
  final EquipmentsRepositoryContract _repository;

  const UpdateEquipmentDetailsUseCase(this._repository);

  Future<String> call({
    required int id,
    required Map<String, dynamic> payload,
  }) {
    return _repository.updateDetails(id: id, payload: payload);
  }
}
