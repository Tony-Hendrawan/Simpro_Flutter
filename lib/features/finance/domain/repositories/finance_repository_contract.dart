import '../entities/finance_dashboard_entity.dart';

abstract interface class FinanceRepositoryContract {
  Future<FinanceDashboardEntity> fetchFinance({
    String type = '',
    String search = '',
    int? projectId,
    String periodMode = 'monthly',
    int? month,
    int? year,
    String? dateFrom,
    String? dateTo,
    String? category,
    bool includeVoided = true,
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
    Map<String, dynamic> extraData = const {},
  });

  Future<String> storeTransactionsBatch({
    required int projectId,
    required List<Map<String, dynamic>> items,
  });

  Future<String> updateExtraData(
    int id, {
    required String fieldKey,
    required String fieldValue,
  });

  Future<String> voidTransaction(int id, String reason);

  Future<String> updateTransaction(
    int id, {
    required int projectId,
    required String type,
    required String category,
    required double amount,
    required String date,
    required String description,
  });

  Future<String> deleteTransaction(int id);

  Future<({int id, String documentNumber, String documentType, String pdfPath})>
  generateDocumentFromTransaction(int id, {required String documentType});

  Future<String> createCategory({required String name, required String type});

  Future<String> updateCategory(
    int id, {
    required String name,
    required String type,
  });

  Future<String> toggleCategory(int id);
}
