class FinanceTransactionEntity {
  final int id;
  final int? projectId;
  final String projectName;
  final String category;
  final String description;
  final double amount;
  final String date;
  final String? rawDate;
  final String type; // 'income', 'expense'
  final String source; // 'manual', 'system', etc.
  final String? voidedAt;
  final String? voidReason;
  final Map<String, dynamic> extraData;
  final bool isPendingSync;

  const FinanceTransactionEntity({
    required this.id,
    this.projectId,
    required this.projectName,
    required this.category,
    required this.description,
    required this.amount,
    required this.date,
    this.rawDate,
    required this.type,
    this.source = 'manual',
    this.voidedAt,
    this.voidReason,
    this.extraData = const {},
    this.isPendingSync = false,
  });

  bool get isVoided => voidedAt != null && voidedAt!.isNotEmpty;
  bool get isSystem => source == 'system';
}
