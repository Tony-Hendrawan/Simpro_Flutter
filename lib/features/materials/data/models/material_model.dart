import '../../domain/entities/material_entity.dart';
import '../../domain/entities/material_transaction_entity.dart';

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

class MaterialTransactionModel extends MaterialTransactionEntity {
  const MaterialTransactionModel({
    required super.id,
    required super.materialId,
    required super.materialName,
    required super.materialUnit,
    required super.type,
    required super.quantity,
    super.supplier,
    super.projectId,
    super.projectName,
    required super.transactionDate,
    super.recordedBy,
    super.hasDeliveryOrder,
    super.deliveryOrderUrl,
    super.voidedAt,
    super.voidReason,
  });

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
