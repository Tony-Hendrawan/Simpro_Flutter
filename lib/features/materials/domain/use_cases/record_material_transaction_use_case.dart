import '../entities/material_attachment.dart';
import '../repositories/materials_repository_contract.dart';

class RecordMaterialTransactionUseCase {
  final MaterialsRepositoryContract _repository;

  const RecordMaterialTransactionUseCase(this._repository);

  Future<String> call({
    required int materialId,
    required String type,
    required int quantity,
    required String transactionDate,
    String? supplier,
    int? projectId,
    String? deliveryOrderPath,
    MaterialAttachment? deliveryOrderFile,
    bool skipFinanceCharge = false,
  }) {
    return _repository.recordTransaction(
      materialId: materialId,
      type: type,
      quantity: quantity,
      transactionDate: transactionDate,
      supplier: supplier,
      projectId: projectId,
      deliveryOrderPath: deliveryOrderPath,
      deliveryOrderFile: deliveryOrderFile,
      skipFinanceCharge: skipFinanceCharge,
    );
  }
}
