import '../repositories/finance_repository_contract.dart';

class StoreFinanceTransactionUseCase {
  final FinanceRepositoryContract _repository;

  const StoreFinanceTransactionUseCase(this._repository);

  Future<String> call({
    required int projectId,
    int? financeCategoryId,
    String? customCategoryName,
    required String type,
    required double amount,
    required String date,
    required String description,
    Map<String, dynamic> extraData = const {},
  }) {
    return _repository.storeTransaction(
      projectId: projectId,
      financeCategoryId: financeCategoryId,
      customCategoryName: customCategoryName,
      type: type,
      amount: amount,
      date: date,
      description: description,
      extraData: extraData,
    );
  }
}

class StoreFinanceTransactionsBatchUseCase {
  final FinanceRepositoryContract _repository;

  const StoreFinanceTransactionsBatchUseCase(this._repository);

  Future<String> call({
    required int projectId,
    required List<Map<String, dynamic>> items,
  }) {
    return _repository.storeTransactionsBatch(
      projectId: projectId,
      items: items,
    );
  }
}
