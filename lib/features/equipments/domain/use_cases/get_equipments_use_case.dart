import '../entities/equipments_fetch_result.dart';
import '../repositories/equipments_repository_contract.dart';

class GetEquipmentsUseCase {
  final EquipmentsRepositoryContract _repository;

  const GetEquipmentsUseCase(this._repository);

  Future<EquipmentsFetchResult> call({String status = '', String search = ''}) {
    return _repository.fetchEquipments(status: status, search: search);
  }
}
