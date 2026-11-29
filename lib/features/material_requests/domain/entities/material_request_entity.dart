class MaterialRequestEntity {
  final int id;
  final int projectId;
  final int? materialId;
  final int? equipmentId;
  final String requestCode;
  final String projectName;
  final String materialName;
  final double quantity;
  final int? remainingReturnableQty;
  final String unit;
  final double pricePerUnit;
  final double estimatedCost;
  final String status; // 'pending', 'approved', 'delivered', 'rejected'
  final String statusLabel;
  final String destinationType;
  final String destinationLabel;
  final String? paymentMethod;
  final String? paymentReference;
  final bool hasPaymentProof;
  final String? paymentProofUrl;
  final bool hasPurchaseNota;
  final String? purchaseNotaUrl;
  final String? notes;
  final String? rejectionReason;
  final String requestedBy;
  final String date;

  const MaterialRequestEntity({
    required this.id,
    this.projectId = 0,
    this.materialId,
    this.equipmentId,
    required this.requestCode,
    required this.projectName,
    required this.materialName,
    required this.quantity,
    this.remainingReturnableQty,
    required this.unit,
    this.pricePerUnit = 0,
    required this.estimatedCost,
    required this.status,
    this.statusLabel = '',
    this.destinationType = 'project',
    this.destinationLabel = '',
    this.paymentMethod,
    this.paymentReference,
    this.hasPaymentProof = false,
    this.paymentProofUrl,
    this.hasPurchaseNota = false,
    this.purchaseNotaUrl,
    this.notes,
    this.rejectionReason,
    required this.requestedBy,
    required this.date,
  });
}
