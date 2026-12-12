import '../repositories/materials_repository_contract.dart';

class ReturnMaterialLeftoverUseCase {
  final MaterialsRepositoryContract _repository;

  const ReturnMaterialLeftoverUseCase(this._repository);

  Future<String> call({
    required int materialRequestId,
    required int quantity,
    String? notes,
  }) {
    return _repository.returnProjectLeftover(
      materialRequestId: materialRequestId,
      quantity: quantity,
      notes: notes,
    );
  }
}
