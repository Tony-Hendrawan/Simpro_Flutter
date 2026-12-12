class MaterialTransactionEntity {
  final int id;
  final int materialId;
  final String materialName;
  final String materialUnit;
  final String type;
  final int quantity;
  final String? supplier;
  final int? projectId;
  final String? projectName;
  final String transactionDate;
  final String? recordedBy;
  final bool hasDeliveryOrder;
  final String? deliveryOrderUrl;
  final String? voidedAt;
  final String? voidReason;

  const MaterialTransactionEntity({
    required this.id,
    required this.materialId,
    required this.materialName,
    required this.materialUnit,
    required this.type,
    required this.quantity,
    this.supplier,
    this.projectId,
    this.projectName,
    required this.transactionDate,
    this.recordedBy,
    this.hasDeliveryOrder = false,
    this.deliveryOrderUrl,
    this.voidedAt,
    this.voidReason,
  });

  bool get isVoided => voidedAt != null && voidedAt!.isNotEmpty;
}
