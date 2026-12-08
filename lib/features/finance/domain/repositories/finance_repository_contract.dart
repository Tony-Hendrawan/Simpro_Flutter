import '../entities/finance_dashboard_entity.dart';

abstract interface class FinanceRepositoryContract {
  Future<FinanceDashboardEntity> fetchFinance({
    String type = '',
    String search = '',
    int? projectId,
  });
  Future<List<Map<String, dynamic>>> fetchCategories();
  Future<List<Map<String, dynamic>>> fetchInvoices();
  Future<String> storeTransaction({
    required int projectId,
    int? financeCategoryId,
    String? customCategoryName,
    required String type,
    required double amount,
    required String date,
    required String description,
  });
  Future<String> voidTransaction(int id, String reason);
}
