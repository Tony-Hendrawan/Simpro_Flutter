import '../../../../core/ui/app_formatters.dart';
import '../../domain/entities/material_request_entity.dart';

class MaterialRequestModel extends MaterialRequestEntity {
  const MaterialRequestModel({
    required super.id,
    super.projectId,
    super.materialId,
    super.equipmentId,
    required super.requestCode,
    required super.projectName,
    required super.materialName,
    required super.quantity,
    super.remainingReturnableQty,
    required super.unit,
    super.pricePerUnit,
    required super.estimatedCost,
    required super.status,
    super.statusLabel,
    super.destinationType,
    super.destinationLabel,
    super.paymentMethod,
    super.paymentReference,
    super.hasPaymentProof,
    super.paymentProofUrl,
    super.hasPurchaseNota,
    super.purchaseNotaUrl,
    super.notes,
    super.rejectionReason,
    required super.requestedBy,
    required super.date,
  });

  factory MaterialRequestModel.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as num?)?.toInt() ?? 0;
    final project = json['project'] is Map
        ? Map<String, dynamic>.from(json['project'] as Map)
        : null;
    final requester = json['requester'] is Map
        ? Map<String, dynamic>.from(json['requester'] as Map)
        : null;
    final qty = (json['quantity'] as num?)?.toDouble() ?? 0.0;
    final unitPrice = (json['price_per_unit'] as num?)?.toDouble() ?? 0.0;

    return MaterialRequestModel(
      id: id,
      projectId: (json['project_id'] as num?)?.toInt() ?? 0,
      materialId: (json['material_id'] as num?)?.toInt(),
      equipmentId: (json['equipment_id'] as num?)?.toInt(),
      requestCode: 'REQ-${id.toString().padLeft(4, '0')}',
      projectName: project?['name']?.toString() ??
          json['project_name']?.toString() ??
          'Proyek #${json['project_id'] ?? '-'}',
      materialName: json['material_name']?.toString() ?? '-',
      quantity: qty,
      remainingReturnableQty:
          (json['remaining_returnable_qty'] as num?)?.toInt(),
      unit: json['material_unit']?.toString() ?? 'Unit',
      pricePerUnit: unitPrice,
      estimatedCost:
          (json['total_cost'] as num?)?.toDouble() ?? (qty * unitPrice),
      status: json['status']?.toString() ?? 'pending',
      statusLabel: json['status_label']?.toString() ?? '',
      destinationType: json['destination_type']?.toString() ?? 'project',
      destinationLabel: json['destination_label']?.toString() ?? '',
      paymentMethod: json['payment_method']?.toString(),
      paymentReference: json['payment_reference']?.toString(),
      hasPaymentProof: json['has_payment_proof'] == true,
      paymentProofUrl: json['payment_proof_url']?.toString(),
      hasPurchaseNota: json['has_purchase_nota'] == true,
      purchaseNotaUrl: json['purchase_nota_url']?.toString(),
      notes: json['notes']?.toString(),
      rejectionReason: json['rejection_reason']?.toString(),
      requestedBy: requester?['name']?.toString() ?? '-',
      date: AppFormatters.dateShort(json['created_at']?.toString()),
    );
  }
}
