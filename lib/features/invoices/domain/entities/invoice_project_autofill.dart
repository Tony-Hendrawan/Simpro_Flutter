class ProjectAutofillEntry {
  final int projectId;
  final String projectCode;
  final String projectName;
  final String recipientName;
  final String recipientAddress;

  const ProjectAutofillEntry({
    required this.projectId,
    required this.projectCode,
    required this.projectName,
    required this.recipientName,
    required this.recipientAddress,
  });
}

class UnpaidInvoiceRef {
  final int id;
  final int? projectId;
  final String documentNumber;
  final String? subject;
  final String recipientName;
  final String? recipientAddress;
  final double totalAmount;
  final String status;

  const UnpaidInvoiceRef({
    required this.id,
    this.projectId,
    required this.documentNumber,
    this.subject,
    required this.recipientName,
    this.recipientAddress,
    this.totalAmount = 0,
    this.status = 'unpaid',
  });

  factory UnpaidInvoiceRef.fromJson(Map<String, dynamic> json) {
    return UnpaidInvoiceRef(
      id: (json['id'] as num?)?.toInt() ?? 0,
      projectId: (json['project_id'] as num?)?.toInt(),
      documentNumber: json['document_number']?.toString() ?? '',
      subject: json['subject']?.toString(),
      recipientName: json['recipient_name']?.toString() ?? '',
      recipientAddress: json['recipient_address']?.toString(),
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0,
      status: json['status']?.toString() ?? 'unpaid',
    );
  }
}

class RecipientClientOption {
  final int id;
  final String name;
  final String company;
  final String category;
  final String address;

  const RecipientClientOption({
    required this.id,
    required this.name,
    this.company = '',
    this.category = 'Klien',
    this.address = '',
  });

  String get displayName => company.trim().isNotEmpty ? company.trim() : name;

  String get dropdownLabel => '$displayName (${category.isEmpty ? 'Klien' : category})';

  factory RecipientClientOption.fromJson(Map<String, dynamic> json) {
    return RecipientClientOption(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      company: json['company']?.toString() ?? '',
      category: json['category']?.toString() ?? 'Klien',
      address: json['address']?.toString() ?? '',
    );
  }
}

class InvoiceProjectAutofill {
  final Map<int, ProjectAutofillEntry> byProject;
  final Map<String, String> nextNumbers;
  final List<UnpaidInvoiceRef> unpaidInvoices;
  final List<RecipientClientOption> clients;

  const InvoiceProjectAutofill({
    required this.byProject,
    required this.nextNumbers,
    this.unpaidInvoices = const [],
    this.clients = const [],
  });
}
