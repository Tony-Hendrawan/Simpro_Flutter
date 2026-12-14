import '../repositories/finance_repository_contract.dart';

class UpdateFinanceExtraDataUseCase {
  final FinanceRepositoryContract _repository;

  const UpdateFinanceExtraDataUseCase(this._repository);

  Future<String> call(
    int id, {
    required String fieldKey,
    required String fieldValue,
  }) {
    return _repository.updateExtraData(
      id,
      fieldKey: fieldKey,
      fieldValue: fieldValue,
    );
  }
}
