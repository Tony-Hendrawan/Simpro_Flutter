import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/ui/app_formatters.dart';
import '../models/finance_transaction_model.dart';
import '../../domain/entities/finance_dashboard_entity.dart';
import '../../domain/repositories/finance_repository_contract.dart';

class FinanceDashboardData extends FinanceDashboardEntity {
  const FinanceDashboardData({
    super.totalBudget,
    super.totalSpent,
    super.totalIncome,
    super.totalExpense,
    super.transactions,
    super.fromCache,
  });

  factory FinanceDashboardData.fromRaw(
    Map<String, dynamic> raw, {
    bool fromCache = false,
    String typeFilter = '',
    String searchFilter = '',
    int? projectIdFilter,
  }) {
    final summary = raw['summary'] is Map
        ? Map<String, dynamic>.from(raw['summary'] as Map)
        : const <String, dynamic>{};
    final needle = searchFilter.trim().toLowerCase();
    final txList = (raw['data'] as List? ?? const [])
        .whereType<Map>()
        .where((t) {
          if (typeFilter.isNotEmpty && '${t['type'] ?? ''}' != typeFilter) {
            return false;
          }
          if (projectIdFilter != null &&
              (t['project_id'] as num?)?.toInt() != projectIdFilter) {
            return false;
          }
          if (needle.isNotEmpty) {
            final hay =
                '${t['project_name'] ?? ''} ${t['category'] ?? ''} ${t['description'] ?? ''}'
                    .toLowerCase();
            if (!hay.contains(needle)) return false;
          }
          return true;
        })
        .map((t) {
          final m = Map<String, dynamic>.from(t);
          final src = (m['source'] as String?)?.trim() ?? '';
          return FinanceTransactionModel(
            id: (m['id'] as num?)?.toInt() ?? 0,
            projectName: m['project_name'] as String? ?? '-',
            category: m['category'] as String? ?? '-',
            description: m['description'] as String? ?? '',
            amount: (m['amount'] as num?)?.toDouble() ?? 0.0,
            date: AppFormatters.dateShort(m['date'] as String?),
            type: m['type'] as String? ?? 'expense',
            source: src.isEmpty ? 'manual' : src,
          );
        })
        .toList();

    return FinanceDashboardData(
      totalBudget: (summary['total_budget'] as num?)?.toDouble() ?? 0,
      totalSpent: (summary['total_spent'] as num?)?.toDouble() ?? 0,
      totalIncome: (summary['total_income'] as num?)?.toDouble() ?? 0,
      totalExpense: (summary['total_expense'] as num?)?.toDouble() ?? 0,
      transactions: txList,
      fromCache: fromCache,
    );
  }
}

class FinanceRepository implements FinanceRepositoryContract {
  static const _cacheKey = 'finance.summary';

  @override
  Future<FinanceDashboardData> fetchFinance({
    String type = '',
    String search = '',
    int? projectId,
  }) async {
    if (!AppServices.isInitialized) return const FinanceDashboardData();
    final services = AppServices.instance;
    final filtered =
        type.isNotEmpty || search.trim().isNotEmpty || projectId != null;
    try {
      final res = await services.apiClient.get(
        '/finance',
        query: {
          if (type.isNotEmpty) 'type': type,
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'project_id': ?projectId,
          'per_page': 40,
        },
      );
      if (!filtered) {
        await services.db.writeCache(_cacheKey, res.raw);
      }
      return FinanceDashboardData.fromRaw(res.raw);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheMap(_cacheKey);
        if (cached != null) {
          return FinanceDashboardData.fromRaw(
            cached,
            fromCache: true,
            typeFilter: type,
            searchFilter: search,
            projectIdFilter: projectId,
          );
        }
      }
      rethrow;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchCategories() async {
    if (!AppServices.isInitialized) return const [];
    final res = await AppServices.instance.apiClient.get('/finance/categories');
    return res.dataList
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Future<String> storeTransaction({
    required int projectId,
    int? financeCategoryId,
    String? customCategoryName,
    required String type,
    required double amount,
    required String date,
    required String description,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final res = await AppServices.instance.apiClient.post(
      '/finance/transactions',
      body: {
        'project_id': projectId,
        'finance_category_id': ?financeCategoryId,
        if (customCategoryName != null && customCategoryName.isNotEmpty)
          'custom_category_name': customCategoryName,
        'type': type,
        'amount': amount,
        'date': date,
        'description': description,
      },
    );
    return res.message;
  }

  @override
  Future<String> voidTransaction(int id, String reason) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final res = await AppServices.instance.apiClient.post(
      '/finance/transactions/$id/void',
      body: {'reason': reason.trim()},
    );
    return res.message;
  }

  @override
  Future<List<Map<String, dynamic>>> fetchInvoices() async {
    if (!AppServices.isInitialized) return const [];
    final res = await AppServices.instance.apiClient.get('/invoices');
    return res.dataList
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
}
