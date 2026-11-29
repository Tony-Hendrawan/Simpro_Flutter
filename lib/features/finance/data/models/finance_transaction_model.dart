import '../../domain/entities/finance_transaction_entity.dart';

class FinanceTransactionModel extends FinanceTransactionEntity {
  const FinanceTransactionModel({
    required super.id,
    required super.projectName,
    required super.category,
    required super.description,
    required super.amount,
    required super.date,
    required super.type,
    super.source,
  });
}
