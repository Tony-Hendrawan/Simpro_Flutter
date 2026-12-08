import '../repositories/finance_repository_contract.dart';

class VoidFinanceTransactionUseCase {
  final FinanceRepositoryContract _repository;

  const VoidFinanceTransactionUseCase(this._repository);

  Future<String> call(int id, String reason) {
    return _repository.voidTransaction(id, reason);
  }
}
