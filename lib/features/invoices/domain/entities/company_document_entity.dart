class CompanyDocumentItemEntity {
  final String description;
  final double qty;
  final String unit;
  final double unitPrice;
  final String? condition;

  const CompanyDocumentItemEntity({
    required this.description,
    this.qty = 1,
    this.unit = 'unit',
    this.unitPrice = 0,
    this.condition,
  });

  double get lineTotal => qty * unitPrice;

  factory CompanyDocumentItemEntity.fromJson(Map<String, dynamic> json) {
    return CompanyDocumentItemEntity(
      description: json['description'] as String? ?? '-',
      qty: (json['qty'] as num?)?.toDouble() ?? 1,
      unit: json['unit'] as String? ?? 'unit',
      unitPrice: (json['unit_price'] as num?)?.toDouble() ?? 0,
      condition: json['condition'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'description': description,
    'qty': qty,
    'unit': unit,
    'unit_price': unitPrice,
    if (condition != null && condition!.isNotEmpty) 'condition': condition,
  };
}

class CompanyDocumentEntity {
  final int id;
  final String documentType;
  final String typeLabel;
  final String documentNumber;
  final String? subject;
  final String? issuedDate;
  final String? dueDate;
  final String recipientName;
  final String? recipientAddress;
  final double subtotal;
  final double taxAmount;
  final double totalAmount;
  final String status;
  final String statusLabel;
  final bool isRevoked;
  final String? revokedAt;
  final String? revocationReason;
  final int? projectId;
  final String? projectCode;
  final String projectName;
  final String? pdfUrl;
  final String? verificationUrl;
  final List<CompanyDocumentItemEntity> items;
  final String? notes;
  final String? signerName;
  final String? signerTitle;
  final DateTime? createdAt;

  const CompanyDocumentEntity({
    required this.id,
    required this.documentType,
    required this.typeLabel,
    required this.documentNumber,
    this.subject,
    this.issuedDate,
    this.dueDate,
    required this.recipientName,
    this.recipientAddress,
    this.subtotal = 0,
    this.taxAmount = 0,
    this.totalAmount = 0,
    this.status = 'unpaid',
    this.statusLabel = 'Belum Lunas',
    this.isRevoked = false,
    this.revokedAt,
    this.revocationReason,
    this.projectId,
    this.projectCode,
    this.projectName = '-',
    this.pdfUrl,
    this.verificationUrl,
    this.items = const [],
    this.notes,
    this.signerName,
    this.signerTitle,
    this.createdAt,
  });

  bool get isBillingType =>
      documentType == 'invoice' || documentType == 'receipt';

  bool get isPaid => status == 'paid';

  CompanyDocumentEntity copyWith({
    String? status,
    String? statusLabel,
    bool? isRevoked,
    String? revocationReason,
  }) {
    return CompanyDocumentEntity(
      id: id,
      documentType: documentType,
      typeLabel: typeLabel,
      documentNumber: documentNumber,
      subject: subject,
      issuedDate: issuedDate,
      dueDate: dueDate,
      recipientName: recipientName,
      recipientAddress: recipientAddress,
      subtotal: subtotal,
      taxAmount: taxAmount,
      totalAmount: totalAmount,
      status: status ?? this.status,
      statusLabel: statusLabel ?? this.statusLabel,
      isRevoked: isRevoked ?? this.isRevoked,
      revokedAt: revokedAt,
      revocationReason: revocationReason ?? this.revocationReason,
      projectId: projectId,
      projectCode: projectCode,
      projectName: projectName,
      pdfUrl: pdfUrl,
      verificationUrl: verificationUrl,
      items: items,
      notes: notes,
      signerName: signerName,
      signerTitle: signerTitle,
      createdAt: createdAt,
    );
  }

  factory CompanyDocumentEntity.fromJson(Map<String, dynamic> json) {
    final project = json['project'] is Map
        ? Map<String, dynamic>.from(json['project'] as Map)
        : null;
    final rawItems = json['items'] as List? ?? const [];
    final docType = json['document_type']?.toString() ?? 'invoice';
    final status = json['status']?.toString() ?? 'unpaid';
    final isBilling = docType == 'invoice' || docType == 'receipt';
    final isRevoked = json['is_revoked'] == true;
    final defaultStatusLabel = isRevoked
        ? 'Dicabut'
        : (!isBilling
              ? 'Terbit'
              : (status == 'paid' ? 'Lunas' : 'Belum Lunas'));

    return CompanyDocumentEntity(
      id: (json['id'] as num?)?.toInt() ?? 0,
      documentType: docType,
      typeLabel: json['type_label']?.toString() ?? 'Invoice',
      documentNumber: json['document_number']?.toString() ?? '-',
      subject: json['subject']?.toString(),
      issuedDate: json['issued_date']?.toString(),
      dueDate: json['due_date']?.toString(),
      recipientName: json['recipient_name']?.toString() ?? '-',
      recipientAddress: json['recipient_address']?.toString(),
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0,
      taxAmount: (json['tax_amount'] as num?)?.toDouble() ?? 0,
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
      status: status,
      statusLabel: json['status_label']?.toString() ?? defaultStatusLabel,
      isRevoked: isRevoked,
      revokedAt: json['revoked_at']?.toString(),
      revocationReason: json['revocation_reason']?.toString(),
      projectId: (json['project_id'] as num?)?.toInt(),
      projectCode: project?['project_code']?.toString(),
      projectName: project?['name']?.toString() ?? '-',
      pdfUrl: json['pdf_url']?.toString(),
      verificationUrl: json['verification_url']?.toString(),
      items: rawItems
          .whereType<Map>()
          .map(
            (item) => CompanyDocumentItemEntity.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList(),
      notes: json['notes']?.toString(),
      signerName: json['signer_name']?.toString(),
      signerTitle: json['signer_title']?.toString(),
      createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
    );
  }
}

class CompanyDocumentStats {
  final int totalCount;
  final int paidCount;
  final int unpaidCount;
  final double totalAmount;
  final double paidAmount;
  final double unpaidAmount;

  const CompanyDocumentStats({
    this.totalCount = 0,
    this.paidCount = 0,
    this.unpaidCount = 0,
    this.totalAmount = 0,
    this.paidAmount = 0,
    this.unpaidAmount = 0,
  });

  factory CompanyDocumentStats.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const CompanyDocumentStats();
    return CompanyDocumentStats(
      totalCount:
          (json['total_count'] as num?)?.toInt() ??
          (json['total'] as num?)?.toInt() ??
          0,
      paidCount:
          (json['paid_count'] as num?)?.toInt() ??
          (json['paid'] as num?)?.toInt() ??
          0,
      unpaidCount:
          (json['unpaid_count'] as num?)?.toInt() ??
          (json['unpaid'] as num?)?.toInt() ??
          0,
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
      paidAmount: (json['paid_amount'] as num?)?.toDouble() ?? 0,
      unpaidAmount: (json['unpaid_amount'] as num?)?.toDouble() ?? 0,
    );
  }
}
