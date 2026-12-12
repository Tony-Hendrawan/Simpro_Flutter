import '../entities/equipment_rental_entity.dart';
import '../repositories/equipments_repository_contract.dart';

class GetEquipmentRentalsUseCase {
  final EquipmentsRepositoryContract _repository;

  const GetEquipmentRentalsUseCase(this._repository);

  Future<List<EquipmentRentalEntity>> call() {
    return _repository.fetchRentals();
  }
}
