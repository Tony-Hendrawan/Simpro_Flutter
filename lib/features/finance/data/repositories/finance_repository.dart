import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../../../core/ui/app_formatters.dart';
import '../../domain/entities/finance_dashboard_entity.dart';
import '../../domain/entities/finance_transaction_entity.dart';
import '../../domain/repositories/finance_repository_contract.dart';
import '../models/finance_transaction_model.dart';

class FinanceOfflineQueuedException implements Exception {
  final String message;

  const FinanceOfflineQueuedException(this.message);

  @override
  String toString() => message;
}

class FinanceDashboardData extends FinanceDashboardEntity {
  const FinanceDashboardData({
    super.totalBudget,
    super.totalSpent,
    super.totalIncome,
    super.totalExpense,
    super.materialDeliveredValue,
    super.materialPendingValue,
    super.equipmentActiveDailyCost,
    super.equipmentBorrowedCount,
    super.incomeCategoryBreakdown,
    super.expenseCategoryBreakdown,
    super.transactions,
    super.fromCache,
  });

  static List<FinanceCategoryStat> _parseBreakdown(
    dynamic rawList,
    double grandTotal,
  ) {
    final items = (rawList as List? ?? const [])
        .whereType<Map>()
        .map((row) {
          final total = (row['total'] as num?)?.toDouble() ?? 0.0;
          final pct =
              (row['percentage'] as num?)?.toDouble() ??
              (grandTotal > 0 ? (total / grandTotal) * 100.0 : 0.0);
          return FinanceCategoryStat(
            category: '${row['category'] ?? 'Lainnya'}'.trim().isEmpty
                ? 'Lainnya'
                : '${row['category']}',
            total: total,
            count: (row['count'] as num?)?.toInt() ?? 0,
            percentage: double.parse(pct.toStringAsFixed(1)),
          );
        })
        .where((e) => e.total > 0)
        .toList();
    items.sort((a, b) => b.total.compareTo(a.total));
    return items;
  }

  factory FinanceDashboardData.fromRaw(
    Map<String, dynamic> raw, {
    bool fromCache = false,
    String typeFilter = '',
    String searchFilter = '',
    int? projectIdFilter,
    String? categoryFilter,
    bool includeVoided = true,
  }) {
    final summary = raw['summary'] is Map
        ? Map<String, dynamic>.from(raw['summary'] as Map)
        : const <String, dynamic>{};
    final needle = searchFilter.trim().toLowerCase();
    final txList = (raw['data'] as List? ?? const [])
        .whereType<Map>()
        .where((t) {
          if (!includeVoided && t['voided_at'] != null) return false;
          if (typeFilter.isNotEmpty && '${t['type'] ?? ''}' != typeFilter) {
            return false;
          }
          if (projectIdFilter != null &&
              (t['project_id'] as num?)?.toInt() != projectIdFilter) {
            return false;
          }
          if (categoryFilter != null &&
              categoryFilter.isNotEmpty &&
              '${t['category'] ?? ''}' != categoryFilter) {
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
          final rawExtra = m['extra_data'];
          final extraMap = rawExtra is Map
              ? Map<String, dynamic>.from(rawExtra)
              : const <String, dynamic>{};
          return FinanceTransactionModel(
            id: (m['id'] as num?)?.toInt() ?? 0,
            projectId: (m['project_id'] as num?)?.toInt(),
            projectName: m['project_name'] as String? ?? '-',
            category: m['category'] as String? ?? '-',
            description: m['description'] as String? ?? '',
            amount: (m['amount'] as num?)?.toDouble() ?? 0.0,
            date: AppFormatters.dateShort(m['date'] as String?),
            rawDate: m['date']?.toString(),
            type: m['type'] as String? ?? 'expense',
            source: src.isEmpty ? 'manual' : src,
            voidedAt: m['voided_at']?.toString(),
            voidReason: m['void_reason']?.toString(),
            extraData: extraMap,
          );
        })
        .toList();

    final totalIncome = (summary['total_income'] as num?)?.toDouble() ?? 0;
    final totalExpense = (summary['total_expense'] as num?)?.toDouble() ?? 0;

    return FinanceDashboardData(
      totalBudget: (summary['total_budget'] as num?)?.toDouble() ?? 0,
      totalSpent: (summary['total_spent'] as num?)?.toDouble() ?? 0,
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      materialDeliveredValue:
          (summary['material_delivered_value'] as num?)?.toDouble() ?? 0,
      materialPendingValue:
          (summary['material_pending_value'] as num?)?.toDouble() ?? 0,
      equipmentActiveDailyCost:
          (summary['equipment_active_daily_cost'] as num?)?.toDouble() ?? 0,
      equipmentBorrowedCount:
          (summary['equipment_borrowed_count'] as num?)?.toInt() ?? 0,
      incomeCategoryBreakdown: _parseBreakdown(
        raw['income_category_breakdown'],
        totalIncome,
      ),
      expenseCategoryBreakdown: _parseBreakdown(
        raw['expense_category_breakdown'] ?? raw['category_breakdown'],
        totalExpense,
      ),
      transactions: txList,
      fromCache: fromCache,
    );
  }
}

class FinanceRepository implements FinanceRepositoryContract {
  static const _cacheKey = 'finance.summary';
  static const _categoriesCacheKey = 'finance.categories';

  @override
  Future<FinanceDashboardData> fetchFinance({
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
  }) async {
    if (!AppServices.isInitialized) return const FinanceDashboardData();
    final services = AppServices.instance;
    final filtered =
        type.isNotEmpty ||
        search.trim().isNotEmpty ||
        projectId != null ||
        periodMode != 'monthly' ||
        (dateFrom != null && dateFrom.isNotEmpty) ||
        (dateTo != null && dateTo.isNotEmpty) ||
        (category != null && category.isNotEmpty) ||
        !includeVoided;

    final pending = await _pendingOutboxTransactions();

    try {
      final res = await services.apiClient.get(
        '/finance',
        query: {
          if (type.isNotEmpty) 'type': type,
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'project_id': ?projectId,
          'period_mode': periodMode,
          'month': ?month,
          'year': ?year,
          if (dateFrom != null && dateFrom.isNotEmpty) 'date_from': dateFrom,
          if (dateTo != null && dateTo.isNotEmpty) 'date_to': dateTo,
          if (category != null && category.isNotEmpty) 'category': category,
          'include_voided': includeVoided ? '1' : '0',
          'per_page': 50,
        },
      );
      if (!filtered) {
        await services.db.writeCache(_cacheKey, res.raw);
      }
      final parsed = FinanceDashboardData.fromRaw(res.raw);
      return _mergePendingIntoDashboard(
        parsed,
        pending,
        projectId: projectId,
        periodMode: periodMode,
        month: month,
        year: year,
        dateFrom: dateFrom,
        dateTo: dateTo,
        fromCache: false,
      );
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheMap(_cacheKey);
        if (cached != null) {
          final parsed = FinanceDashboardData.fromRaw(
            cached,
            fromCache: true,
            typeFilter: type,
            searchFilter: search,
            projectIdFilter: projectId,
            categoryFilter: category,
            includeVoided: includeVoided,
          );
          return _mergePendingIntoDashboard(
            parsed,
            pending,
            projectId: projectId,
            periodMode: periodMode,
            month: month,
            year: year,
            dateFrom: dateFrom,
            dateTo: dateTo,
            fromCache: true,
          );
        }
        if (pending.isNotEmpty) {
          return _mergePendingIntoDashboard(
            const FinanceDashboardData(fromCache: true),
            pending,
            projectId: projectId,
            periodMode: periodMode,
            month: month,
            year: year,
            dateFrom: dateFrom,
            dateTo: dateTo,
            fromCache: true,
          );
        }
      }
      rethrow;
    }
  }

  FinanceDashboardData _mergePendingIntoDashboard(
    FinanceDashboardData base,
    List<FinanceTransactionEntity> pending, {
    int? projectId,
    required String periodMode,
    int? month,
    int? year,
    String? dateFrom,
    String? dateTo,
    required bool fromCache,
  }) {
    final matchingPending = pending.where((tx) {
      if (projectId != null && tx.projectId != projectId) return false;
      final dt = DateTime.tryParse(tx.rawDate ?? '');
      if (dt != null) {
        if (dateFrom != null && dateFrom.isNotEmpty) {
          final start = DateTime.tryParse(dateFrom);
          if (start != null && dt.isBefore(start)) return false;
        }
        if (dateTo != null && dateTo.isNotEmpty) {
          final end = DateTime.tryParse(dateTo);
          if (end != null && dt.isAfter(end.add(const Duration(days: 1)))) {
            return false;
          }
        }
        if ((dateFrom == null || dateFrom.isEmpty) &&
            (dateTo == null || dateTo.isEmpty)) {
          if (periodMode == 'monthly' && month != null && year != null) {
            if (dt.month != month || dt.year != year) return false;
          } else if (periodMode == 'yearly' && year != null) {
            if (dt.year != year) return false;
          }
        }
      }
      return true;
    }).toList();

    if (matchingPending.isEmpty) {
      return FinanceDashboardData(
        totalBudget: base.totalBudget,
        totalSpent: base.totalSpent,
        totalIncome: base.totalIncome,
        totalExpense: base.totalExpense,
        materialDeliveredValue: base.materialDeliveredValue,
        materialPendingValue: base.materialPendingValue,
        equipmentActiveDailyCost: base.equipmentActiveDailyCost,
        equipmentBorrowedCount: base.equipmentBorrowedCount,
        incomeCategoryBreakdown: base.incomeCategoryBreakdown,
        expenseCategoryBreakdown: base.expenseCategoryBreakdown,
        transactions: base.transactions,
        fromCache: fromCache,
      );
    }

    double extraIncome = 0;
    double extraExpense = 0;
    for (final tx in matchingPending) {
      if (tx.type == 'income') {
        extraIncome += tx.amount;
      } else {
        extraExpense += tx.amount;
      }
    }

    final mergedIncome = base.totalIncome + extraIncome;
    final mergedExpense = base.totalExpense + extraExpense;

    return FinanceDashboardData(
      totalBudget: base.totalBudget,
      totalSpent: base.totalSpent + extraExpense,
      totalIncome: mergedIncome,
      totalExpense: mergedExpense,
      materialDeliveredValue: base.materialDeliveredValue,
      materialPendingValue: base.materialPendingValue,
      equipmentActiveDailyCost: base.equipmentActiveDailyCost,
      equipmentBorrowedCount: base.equipmentBorrowedCount,
      incomeCategoryBreakdown: _mergeBreakdownList(
        base.incomeCategoryBreakdown,
        matchingPending.where((e) => e.type == 'income'),
        mergedIncome,
      ),
      expenseCategoryBreakdown: _mergeBreakdownList(
        base.expenseCategoryBreakdown,
        matchingPending.where((e) => e.type == 'expense'),
        mergedExpense,
      ),
      transactions: [...matchingPending, ...base.transactions],
      fromCache: fromCache,
    );
  }

  List<FinanceCategoryStat> _mergeBreakdownList(
    List<FinanceCategoryStat> existing,
    Iterable<FinanceTransactionEntity> pending,
    double grandTotal,
  ) {
    final map = <String, ({double total, int count})>{
      for (final item in existing)
        item.category: (total: item.total, count: item.count),
    };
    for (final tx in pending) {
      final cat = tx.category.trim().isEmpty ? 'Lainnya' : tx.category;
      final prev = map[cat];
      map[cat] = (
        total: (prev?.total ?? 0) + tx.amount,
        count: (prev?.count ?? 0) + 1,
      );
    }
    final result = map.entries.where((e) => e.value.total > 0).map((e) {
      final pct = grandTotal > 0 ? (e.value.total / grandTotal) * 100.0 : 0.0;
      return FinanceCategoryStat(
        category: e.key,
        total: e.value.total,
        count: e.value.count,
        percentage: double.parse(pct.toStringAsFixed(1)),
      );
    }).toList();
    result.sort((a, b) => b.total.compareTo(a.total));
    return result;
  }

  Future<List<FinanceTransactionEntity>> _pendingOutboxTransactions() async {
    try {
      final rows = await AppServices.instance.db.pendingOutbox();
      final pending = <FinanceTransactionEntity>[];
      for (final row in rows) {
        if (row.kind != 'finance' ||
            row.method != 'POST' ||
            row.path != '/finance/transactions') {
          continue;
        }
        final decoded = await AppServices.instance.outbox.decodePayload(row.payloadJson);
        final m = decoded;
        final rawExtra = m['extra_data'];
        final extraMap = rawExtra is Map
            ? Map<String, dynamic>.from(rawExtra)
            : const <String, dynamic>{};
        pending.add(
          FinanceTransactionModel(
            id: -row.id,
            projectId: int.tryParse('${m['project_id'] ?? ''}'),
            projectName: 'Menunggu Sinkronisasi',
            category: m['custom_category_name']?.toString() ?? 'Transaksi',
            description: m['description']?.toString() ?? row.label,
            amount: (m['amount'] as num?)?.toDouble() ?? 0.0,
            date: AppFormatters.dateShort(m['date']?.toString()),
            rawDate: m['date']?.toString(),
            type: m['type']?.toString() ?? 'expense',
            source: 'manual',
            extraData: extraMap,
            isPendingSync: true,
          ),
        );
      }
      return pending;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<List<Map<String, dynamic>>> fetchCategories() async {
    if (!AppServices.isInitialized) return const [];
    try {
      final res = await AppServices.instance.apiClient.get(
        '/finance/categories',
      );
      await AppServices.instance.db.writeCache(_categoriesCacheKey, {
        'items': res.dataList,
      });
      return res.dataList
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await AppServices.instance.db.readCacheMap(
          _categoriesCacheKey,
        );
        final list = cached?['items'] as List? ?? const [];
        if (list.isNotEmpty) {
          return list
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
      rethrow;
    }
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
    Map<String, dynamic> extraData = const {},
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }

    final body = <String, dynamic>{
      'project_id': projectId,
      'finance_category_id': ?financeCategoryId,
      if (customCategoryName != null && customCategoryName.isNotEmpty)
        'custom_category_name': customCategoryName,
      'type': type,
      'amount': amount,
      'date': date,
      'description': description,
      if (extraData.isNotEmpty) 'extra_data': extraData,
    };

    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'finance.transaction.create',
      entityType: 'finance_transaction',
      operation: 'create',
      label: 'Catat Kas: $description',
      method: 'POST',
      path: '/finance/transactions',
      payload: body,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    if (outcome.status == EnqueueStatus.queuedOffline) {
      throw FinanceOfflineQueuedException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<String> storeTransactionsBatch({
    required int projectId,
    required List<Map<String, dynamic>> items,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final payload = <String, dynamic>{'project_id': projectId, 'items': items};
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'finance.transaction.batch.create',
      entityType: 'finance_transaction_batch',
      operation: 'create',
      label: 'Catat ${items.length} transaksi kas',
      method: 'POST',
      path: '/finance/transactions',
      payload: payload,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    if (outcome.status == EnqueueStatus.queuedOffline) {
      throw FinanceOfflineQueuedException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<String> updateExtraData(
    int id, {
    required String fieldKey,
    required String fieldValue,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'finance.extra_data.update',
      entityType: 'finance_transaction',
      operation: 'update',
      serverEntityId: '$id',
      label: 'Perbarui detail transaksi',
      method: 'PATCH',
      path: '/finance/transactions/$id/extra-data',
      payload: {'field_key': fieldKey.trim(), 'field_value': fieldValue.trim()},
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<String> voidTransaction(int id, String reason) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'finance.transaction.void',
      entityType: 'finance_transaction',
      operation: 'void',
      serverEntityId: '$id',
      label: 'Batalkan transaksi keuangan',
      method: 'POST',
      path: '/finance/transactions/$id/void',
      payload: {'reason': reason.trim()},
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<String> updateTransaction(
    int id, {
    required int projectId,
    required String type,
    required String category,
    required double amount,
    required String date,
    required String description,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final res = await AppServices.instance.apiClient.put(
      '/finance/transactions/$id',
      body: {
        'project_id': projectId,
        'type': type,
        'category': category.trim(),
        'amount': amount,
        'date': date,
        'description': description.trim(),
      },
    );
    return res.message.isNotEmpty
        ? res.message
        : 'Transaksi berhasil diperbarui.';
  }

  @override
  Future<String> deleteTransaction(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final res = await AppServices.instance.apiClient.delete(
      '/finance/transactions/$id',
    );
    return res.message.isNotEmpty ? res.message : 'Transaksi berhasil dihapus.';
  }

  @override
  Future<({int id, String documentNumber, String documentType, String pdfPath})>
  generateDocumentFromTransaction(
    int id, {
    required String documentType,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap. Silakan coba lagi.');
    }
    final res = await AppServices.instance.apiClient.post(
      '/finance/transactions/$id/generate-document',
      body: {'document_type': documentType},
    );
    final data = res.data is Map
        ? Map<String, dynamic>.from(res.data as Map)
        : <String, dynamic>{};
    return (
      id: (data['id'] as num?)?.toInt() ?? 0,
      documentNumber: data['document_number']?.toString() ?? '-',
      documentType: data['document_type']?.toString() ?? documentType,
      pdfPath: data['pdf_path']?.toString() ?? '',
    );
  }

  @override
  Future<String> createCategory({
    required String name,
    required String type,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap.');
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'finance.category.create',
      entityType: 'finance_category',
      operation: 'create',
      label: 'Tambah kategori keuangan',
      method: 'POST',
      path: '/finance/categories',
      payload: {'name': name.trim(), 'type': type},
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<String> updateCategory(
    int id, {
    required String name,
    required String type,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap.');
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'finance.category.update',
      entityType: 'finance_category',
      operation: 'update',
      serverEntityId: '$id',
      label: 'Perbarui kategori keuangan',
      method: 'PUT',
      path: '/finance/categories/$id',
      payload: {'name': name.trim(), 'type': type},
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<String> toggleCategory(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan belum siap.');
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'finance.category.toggle',
      entityType: 'finance_category',
      operation: 'update',
      serverEntityId: '$id',
      label: 'Ubah status kategori keuangan',
      method: 'PATCH',
      path: '/finance/categories/$id/toggle',
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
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
