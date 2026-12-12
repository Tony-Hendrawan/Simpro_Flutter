import '../repositories/equipments_repository_contract.dart';

class CreateEquipmentUseCase {
  final EquipmentsRepositoryContract _repository;

  const CreateEquipmentUseCase(this._repository);

  Future<String> call(Map<String, dynamic> payload) {
    return _repository.createEquipment(payload);
  }
}
