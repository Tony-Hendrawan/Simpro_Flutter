import '../../domain/entities/material_entity.dart';

class MaterialModel extends MaterialEntity {
  const MaterialModel({
    required super.id,
    required super.name,
    super.catalogScope,
    required super.stock,
    required super.minimumStock,
    required super.pricePerUnit,
    required super.unit,
    super.specification,
    super.supplier,
    super.rentalPricePerUnit,
    super.effectivePrice,
    super.isLowStock,
  });

  factory MaterialModel.fromJson(Map<String, dynamic> json) {
    final stock = (json['stock'] as num?)?.toDouble() ?? 0.0;
    final minStock = (json['minimum_stock'] as num?)?.toDouble() ?? 0.0;
    final price = (json['price_per_unit'] as num?)?.toDouble() ?? 0.0;
    return MaterialModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '-',
      catalogScope: json['catalog_scope'] as String? ?? 'warehouse',
      stock: stock,
      minimumStock: minStock,
      unit: json['unit'] as String? ?? 'Pcs',
      pricePerUnit: price,
      rentalPricePerUnit: (json['rental_price_per_unit'] as num?)?.toDouble(),
      effectivePrice: (json['effective_price'] as num?)?.toDouble() ?? price,
      specification: json['specification'] as String?,
      supplier: json['supplier']?.toString(),
      isLowStock: json['is_low_stock'] as bool? ?? (stock <= minStock),
    );
  }
}

class MaterialTransactionModel {
  final int id;
  final int materialId;
  final String materialName;
  final String materialUnit;
  final String type; // 'in' | 'out'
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

  const MaterialTransactionModel({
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

  factory MaterialTransactionModel.fromJson(Map<String, dynamic> json) {
    return MaterialTransactionModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      materialId: (json['material_id'] as num?)?.toInt() ?? 0,
      materialName: json['material_name'] as String? ?? '-',
      materialUnit: json['material_unit'] as String? ?? '',
      type: json['type'] as String? ?? 'out',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      supplier: json['supplier'] as String?,
      projectId: (json['project_id'] as num?)?.toInt(),
      projectName: json['project_name'] as String?,
      transactionDate: json['transaction_date'] as String? ?? '-',
      recordedBy: json['recorded_by'] as String?,
      hasDeliveryOrder: json['has_delivery_order'] as bool? ?? false,
      deliveryOrderUrl: json['delivery_order_url'] as String?,
      voidedAt: json['voided_at'] as String?,
      voidReason: json['void_reason'] as String?,
    );
  }
}
