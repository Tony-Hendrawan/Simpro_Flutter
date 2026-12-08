import 'finance_transaction_entity.dart';

class FinanceDashboardEntity {
  final double totalBudget;
  final double totalSpent;
  final double totalIncome;
  final double totalExpense;
  final List<FinanceTransactionEntity> transactions;
  final bool fromCache;

  const FinanceDashboardEntity({
    this.totalBudget = 0,
    this.totalSpent = 0,
    this.totalIncome = 0,
    this.totalExpense = 0,
    this.transactions = const [],
    this.fromCache = false,
  });
}
