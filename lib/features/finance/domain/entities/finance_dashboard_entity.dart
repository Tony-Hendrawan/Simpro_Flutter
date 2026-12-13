import 'finance_transaction_entity.dart';

class FinanceCategoryStat {
  final String category;
  final double total;
  final int count;
  final double percentage;

  const FinanceCategoryStat({
    required this.category,
    required this.total,
    required this.count,
    required this.percentage,
  });
}

class FinanceDashboardEntity {
  final double totalBudget;
  final double totalSpent;
  final double totalIncome;
  final double totalExpense;
  final double materialDeliveredValue;
  final double materialPendingValue;
  final double equipmentActiveDailyCost;
  final int equipmentBorrowedCount;
  final List<FinanceCategoryStat> incomeCategoryBreakdown;
  final List<FinanceCategoryStat> expenseCategoryBreakdown;
  final List<FinanceTransactionEntity> transactions;
  final bool fromCache;

  const FinanceDashboardEntity({
    this.totalBudget = 0,
    this.totalSpent = 0,
    this.totalIncome = 0,
    this.totalExpense = 0,
    this.materialDeliveredValue = 0,
    this.materialPendingValue = 0,
    this.equipmentActiveDailyCost = 0,
    this.equipmentBorrowedCount = 0,
    this.incomeCategoryBreakdown = const [],
    this.expenseCategoryBreakdown = const [],
    this.transactions = const [],
    this.fromCache = false,
  });

  double get netBalance => totalIncome - totalExpense;
  double get remainingBudget => totalBudget - totalSpent;
  double get utilizationPercent =>
      totalBudget > 0 ? ((totalSpent / totalBudget) * 100).clamp(0, 999) : 0;
}
