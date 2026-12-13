import '../entities/material_entity.dart';
import '../repositories/materials_repository_contract.dart';

class SaveMaterialCatalogUseCase {
  final MaterialsRepositoryContract _repository;

  const SaveMaterialCatalogUseCase(this._repository);

  Future<MaterialEntity> create(Map<String, dynamic> payload) {
    return _repository.createCatalog(payload);
  }

  Future<MaterialEntity> update(int id, Map<String, dynamic> payload) {
    return _repository.updateCatalog(id, payload);
  }
}
