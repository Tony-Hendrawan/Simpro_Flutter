import '../repositories/finance_repository_contract.dart';

class GetFinanceCategoriesUseCase {
  final FinanceRepositoryContract _repository;

  const GetFinanceCategoriesUseCase(this._repository);

  Future<List<Map<String, dynamic>>> call() {
    return _repository.fetchCategories();
  }
}
