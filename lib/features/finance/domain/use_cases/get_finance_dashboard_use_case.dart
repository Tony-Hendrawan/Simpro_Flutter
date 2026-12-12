import '../entities/finance_dashboard_entity.dart';
import '../repositories/finance_repository_contract.dart';

class FinanceDashboardResult {
  final FinanceDashboardEntity? finance;
  final List<Map<String, dynamic>>? invoices;
  final String? financeError;
  final String? invoicesError;

  const FinanceDashboardResult({
    this.finance,
    this.invoices,
    this.financeError,
    this.invoicesError,
  });
}

class GetFinanceDashboardUseCase {
  final FinanceRepositoryContract _repository;

  const GetFinanceDashboardUseCase(this._repository);

  Future<FinanceDashboardResult> call({
    required String type,
    required String search,
    int? projectId,
    String periodMode = 'monthly',
    int? month,
    int? year,
    String? dateFrom,
    String? dateTo,
    String? category,
    bool includeVoided = true,
  }) async {
    FinanceDashboardEntity? finance;
    List<Map<String, dynamic>>? invoices;
    String? financeError;
    String? invoicesError;
    try {
      finance = await _repository.fetchFinance(
        type: type,
        search: search,
        projectId: projectId,
        periodMode: periodMode,
        month: month,
        year: year,
        dateFrom: dateFrom,
        dateTo: dateTo,
        category: category,
        includeVoided: includeVoided,
      );
    } catch (error) {
      financeError = error.toString();
    }
    try {
      invoices = await _repository.fetchInvoices();
    } catch (error) {
      invoicesError = error.toString();
    }
    return FinanceDashboardResult(
      finance: finance,
      invoices: invoices,
      financeError: financeError,
      invoicesError: invoicesError,
    );
  }
}
