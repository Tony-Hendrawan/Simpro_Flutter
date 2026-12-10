import '../../domain/entities/finance_transaction_entity.dart';

class FinanceTransactionModel extends FinanceTransactionEntity {
  const FinanceTransactionModel({
    required super.id,
    super.projectId,
    required super.projectName,
    required super.category,
    required super.description,
    required super.amount,
    required super.date,
    super.rawDate,
    required super.type,
    super.source,
    super.voidedAt,
    super.voidReason,
    super.extraData,
    super.isPendingSync,
  });
}
