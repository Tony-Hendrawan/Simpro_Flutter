import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../domain/entities/company_document_entity.dart';
import '../../domain/entities/invoice_project_autofill.dart';
import '../../domain/entities/invoices_fetch_result.dart' as domain;
import '../../domain/repositories/invoices_repository_contract.dart';

typedef InvoicesFetchResult = domain.InvoicesFetchResult;

class InvoiceOfflineQueuedException implements Exception {
  final String message;
  const InvoiceOfflineQueuedException([
    this.message =
        'Perubahan invoice disimpan di perangkat dan akan otomatis disinkronkan saat online.',
  ]);
  @override
  String toString() => message;
}

class InvoicesRepository implements InvoicesRepositoryContract {
  static const _cacheKey = 'invoices.list';

  static const Map<String, String> defaultTypeLabels = {
    'invoice': 'Invoice Tagihan',
    'receipt': 'Kwitansi Pembayaran',
  };

  @override
  Future<InvoicesFetchResult> fetchInvoices({
    String documentType = '',
    String status = '',
    String search = '',
    int? projectId,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final filtered =
        documentType.isNotEmpty ||
        status.isNotEmpty ||
        search.trim().isNotEmpty ||
        projectId != null;

    try {
      final res = await services.apiClient.get(
        '/invoices',
        query: {
          if (documentType.isNotEmpty) 'document_type': documentType,
          if (status.isNotEmpty) 'status': status,
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'project_id': ?projectId,
          'per_page': 40,
        },
      );

      final parsed = _parseRawResponse(res.raw, filtered: filtered);
      if (!filtered) {
        await services.db.writeCache(_cacheKey, res.raw);
      }
      return parsed;
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await readCached(
          documentType: documentType,
          status: status,
          search: search,
          projectId: projectId,
        );
        if (cached != null) return cached;
      }
      rethrow;
    }
  }

  Future<InvoicesFetchResult?> readCached({
    String documentType = '',
    String status = '',
    String search = '',
    int? projectId,
  }) async {
    if (!AppServices.isInitialized) return null;
    final raw = await AppServices.instance.db.readCacheMap(_cacheKey);
    if (raw == null) return null;
    final full = _parseRawResponse(raw, fromCache: true);

    var list = full.items;
    if (documentType.isNotEmpty) {
      list = list.where((e) => e.documentType == documentType).toList();
    }
    if (status.isNotEmpty) {
      list = list.where((e) => e.status == status).toList();
    }
    if (projectId != null) {
      list = list.where((e) => e.projectId == projectId).toList();
    }
    if (search.trim().isNotEmpty) {
      final q = search.trim().toLowerCase();
      list = list
          .where(
            (e) =>
                e.documentNumber.toLowerCase().contains(q) ||
                e.recipientName.toLowerCase().contains(q) ||
                (e.subject ?? '').toLowerCase().contains(q) ||
                e.projectName.toLowerCase().contains(q),
          )
          .toList();
    }
    return InvoicesFetchResult(
      items: list,
      stats: full.stats,
      catalogLabels: full.catalogLabels,
      nextNumbers: full.nextNumbers,
      fromCache: true,
    );
  }

  InvoicesFetchResult _parseRawResponse(
    Map<String, dynamic> raw, {
    bool fromCache = false,
    bool filtered = false,
  }) {
    final items = (raw['data'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (e) => CompanyDocumentEntity.fromJson(Map<String, dynamic>.from(e)),
        )
        .toList();

    final meta = raw['meta'] is Map
        ? Map<String, dynamic>.from(raw['meta'] as Map)
        : const <String, dynamic>{};

    final rawCatalog = meta['catalog'] is Map
        ? Map<String, dynamic>.from(meta['catalog'] as Map)
        : const <String, dynamic>{};
    final catalogLabels = <String, String>{};
    rawCatalog.forEach((key, value) {
      if (value is Map && value['label'] is String) {
        catalogLabels[key] = value['label'] as String;
      } else if (value is String) {
        catalogLabels[key] = value;
      }
    });

    final rawNumbers = meta['next_numbers'] is Map
        ? Map<String, dynamic>.from(meta['next_numbers'] as Map)
        : const <String, dynamic>{};
    final nextNumbers = rawNumbers.map((k, v) => MapEntry(k, '$v'));

    final rawStats = meta['stats'] is Map
        ? Map<String, dynamic>.from(meta['stats'] as Map)
        : null;

    var stats = CompanyDocumentStats.fromJson(rawStats);
    final activeBilling = items
        .where((i) => !i.isRevoked && i.isBillingType)
        .toList();
    if (rawStats == null && items.isNotEmpty) {
      final paid = activeBilling.where((i) => i.isPaid).toList();
      final unpaid = activeBilling.where((i) => !i.isPaid).toList();
      stats = CompanyDocumentStats(
        totalCount: items.length,
        paidCount: paid.length,
        unpaidCount: unpaid.length,
        totalAmount: activeBilling.fold<double>(0, (s, e) => s + e.totalAmount),
        paidAmount: paid.fold<double>(0, (s, e) => s + e.totalAmount),
        unpaidAmount: unpaid.fold<double>(0, (s, e) => s + e.totalAmount),
      );
    } else if (!filtered && rawStats != null && activeBilling.isNotEmpty) {
      final hasTotalAmt = rawStats.containsKey('total_amount');
      final hasPaidAmt = rawStats.containsKey('paid_amount');
      final hasUnpaidAmt = rawStats.containsKey('unpaid_amount');
      if (!hasTotalAmt || !hasPaidAmt || !hasUnpaidAmt) {
        final paid = activeBilling.where((i) => i.isPaid).toList();
        final unpaid = activeBilling.where((i) => !i.isPaid).toList();
        stats = CompanyDocumentStats(
          totalCount: stats.totalCount > 0 ? stats.totalCount : items.length,
          paidCount: stats.paidCount,
          unpaidCount: stats.unpaidCount,
          totalAmount: hasTotalAmt
              ? stats.totalAmount
              : activeBilling.fold<double>(0, (s, e) => s + e.totalAmount),
          paidAmount: hasPaidAmt
              ? stats.paidAmount
              : paid.fold<double>(0, (s, e) => s + e.totalAmount),
          unpaidAmount: hasUnpaidAmt
              ? stats.unpaidAmount
              : unpaid.fold<double>(0, (s, e) => s + e.totalAmount),
        );
      }
    }

    return InvoicesFetchResult(
      items: items,
      stats: stats,
      catalogLabels: catalogLabels.isNotEmpty
          ? catalogLabels
          : defaultTypeLabels,
      nextNumbers: nextNumbers,
      fromCache: fromCache,
    );
  }

  @override
  Future<InvoiceProjectAutofill> fetchProjectAutofill() async {
    if (!AppServices.isInitialized) {
      return const InvoiceProjectAutofill(
        byProject: <int, ProjectAutofillEntry>{},
        nextNumbers: <String, String>{},
      );
    }
    final res = await AppServices.instance.apiClient.get(
      '/invoices/project-autofill',
    );
    final data = res.dataMap;
    final rawAutofill = data['project_autofill'];
    final map = <int, ProjectAutofillEntry>{};

    if (rawAutofill is Map) {
      rawAutofill.forEach((key, value) {
        if (value is Map) {
          final m = Map<String, dynamic>.from(value);
          final id = int.tryParse('$key') ?? (m['project_id'] as num?)?.toInt();
          if (id != null) {
            map[id] = ProjectAutofillEntry(
              projectId: id,
              projectCode: m['project_code'] as String? ?? '-',
              projectName:
                  m['project_name'] as String? ?? m['name'] as String? ?? '-',
              recipientName:
                  m['recipient_name'] as String? ??
                  m['client_name'] as String? ??
                  '',
              recipientAddress:
                  m['recipient_address'] as String? ??
                  m['client_address'] as String? ??
                  m['location'] as String? ??
                  '',
            );
          }
        }
      });
    }

    final rawNumbers = data['next_numbers'] is Map
        ? Map<String, dynamic>.from(data['next_numbers'] as Map)
        : const <String, dynamic>{};
    final nextNumbers = rawNumbers.map((k, v) => MapEntry(k, '$v'));

    final rawUnpaid = data['unpaid_invoices'] as List? ?? const [];
    final unpaidInvoices = rawUnpaid
        .whereType<Map>()
        .map((e) => UnpaidInvoiceRef.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    final rawClients = data['clients'] as List? ?? const [];
    final clients = rawClients
        .whereType<Map>()
        .map(
          (e) => RecipientClientOption.fromJson(Map<String, dynamic>.from(e)),
        )
        .toList();

    return InvoiceProjectAutofill(
      byProject: map,
      nextNumbers: nextNumbers,
      unpaidInvoices: unpaidInvoices,
      clients: clients,
    );
  }

  @override
  Future<CompanyDocumentEntity> fetchDetail(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res = await AppServices.instance.apiClient.get('/invoices/$id');
    return CompanyDocumentEntity.fromJson(res.dataMap);
  }

  @override
  Future<CompanyDocumentEntity> createDocument({
    required String documentType,
    int? projectId,
    int? referenceInvoiceId,
    String? documentNumber,
    String? subject,
    required String issuedDate,
    String? dueDate,
    required String recipientName,
    String? recipientAddress,
    required List<CompanyDocumentItemEntity> items,
    double? receiptAmount,
    double discountPercent = 0,
    double taxPercent = 0,
    double taxAmount = 0,
    String status = 'unpaid',
    String? paymentMethod,
    String? billingCategory,
    String? notes,
    List<CustomFieldEntry> customFields = const [],
    String? signatureFilePath,
    String? legalisirFilePath,
  }) async {
    return _submitDocument(
      endpoint: '/invoices',
      documentType: documentType,
      projectId: projectId,
      referenceInvoiceId: referenceInvoiceId,
      documentNumber: documentNumber,
      subject: subject,
      issuedDate: issuedDate,
      dueDate: dueDate,
      recipientName: recipientName,
      recipientAddress: recipientAddress,
      items: items,
      receiptAmount: receiptAmount,
      discountPercent: discountPercent,
      taxPercent: taxPercent,
      taxAmount: taxAmount,
      status: status,
      paymentMethod: paymentMethod,
      billingCategory: billingCategory,
      notes: notes,
      customFields: customFields,
      signatureFilePath: signatureFilePath,
      legalisirFilePath: legalisirFilePath,
    );
  }

  @override
  Future<CompanyDocumentEntity> updateDocument(
    int id, {
    required String documentType,
    int? projectId,
    int? referenceInvoiceId,
    String? documentNumber,
    String? subject,
    required String issuedDate,
    String? dueDate,
    required String recipientName,
    String? recipientAddress,
    required List<CompanyDocumentItemEntity> items,
    double? receiptAmount,
    double discountPercent = 0,
    double taxPercent = 0,
    double taxAmount = 0,
    String status = 'unpaid',
    String? paymentMethod,
    String? billingCategory,
    String? notes,
    List<CustomFieldEntry> customFields = const [],
    String? signatureFilePath,
    String? legalisirFilePath,
  }) async {
    return _submitDocument(
      endpoint: '/invoices/$id',
      documentType: documentType,
      projectId: projectId,
      referenceInvoiceId: referenceInvoiceId,
      documentNumber: documentNumber,
      subject: subject,
      issuedDate: issuedDate,
      dueDate: dueDate,
      recipientName: recipientName,
      recipientAddress: recipientAddress,
      items: items,
      receiptAmount: receiptAmount,
      discountPercent: discountPercent,
      taxPercent: taxPercent,
      taxAmount: taxAmount,
      status: status,
      paymentMethod: paymentMethod,
      billingCategory: billingCategory,
      notes: notes,
      customFields: customFields,
      signatureFilePath: signatureFilePath,
      legalisirFilePath: legalisirFilePath,
    );
  }

  Future<CompanyDocumentEntity> _submitDocument({
    required String endpoint,
    required String documentType,
    int? projectId,
    int? referenceInvoiceId,
    String? documentNumber,
    String? subject,
    required String issuedDate,
    String? dueDate,
    required String recipientName,
    String? recipientAddress,
    required List<CompanyDocumentItemEntity> items,
    double? receiptAmount,
    double discountPercent = 0,
    double taxPercent = 0,
    double taxAmount = 0,
    String status = 'unpaid',
    String? paymentMethod,
    String? billingCategory,
    String? notes,
    List<CustomFieldEntry> customFields = const [],
    String? signatureFilePath,
    String? legalisirFilePath,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    if (!await AppServices.instance.connectivity.checkOnline()) {
      throw const ApiException(
        'Pembuatan invoice atau kwitansi memerlukan koneksi internet. Silakan sambungkan perangkat ke internet lalu coba lagi.',
      );
    }
    final hasFiles =
        (signatureFilePath != null && signatureFilePath.trim().isNotEmpty) ||
        (legalisirFilePath != null && legalisirFilePath.trim().isNotEmpty);

    if (!hasFiles) {
      final res = await AppServices.instance.apiClient.post(
        endpoint,
        body: {
          'document_type': documentType,
          'project_id': ?projectId,
          'reference_invoice_id': ?referenceInvoiceId,
          if (documentNumber != null && documentNumber.trim().isNotEmpty)
            'document_number': documentNumber.trim(),
          if (subject != null && subject.trim().isNotEmpty)
            'subject': subject.trim(),
          'issued_date': issuedDate,
          if (dueDate != null && dueDate.trim().isNotEmpty)
            'due_date': dueDate.trim(),
          'recipient_name': recipientName.trim(),
          if (recipientAddress != null && recipientAddress.trim().isNotEmpty)
            'recipient_address': recipientAddress.trim(),
          'items': items.map((e) => e.toJson()).toList(),
          if (receiptAmount != null && receiptAmount > 0)
            'receipt_amount': receiptAmount,
          'discount_percent': discountPercent,
          'tax_percent': taxPercent,
          'tax_amount': taxAmount,
          'status': status,
          if (paymentMethod != null && paymentMethod.trim().isNotEmpty)
            'payment_method': paymentMethod.trim(),
          if (billingCategory != null && billingCategory.trim().isNotEmpty)
            'billing_category': billingCategory.trim(),
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          if (customFields.isNotEmpty)
            'custom_fields': customFields.map((e) => e.toJson()).toList(),
        },
      );
      return CompanyDocumentEntity.fromJson(res.dataMap);
    }

    final fields = <String, String>{
      'document_type': documentType,
      if (projectId != null) 'project_id': '$projectId',
      if (referenceInvoiceId != null)
        'reference_invoice_id': '$referenceInvoiceId',
      if (documentNumber != null && documentNumber.trim().isNotEmpty)
        'document_number': documentNumber.trim(),
      if (subject != null && subject.trim().isNotEmpty)
        'subject': subject.trim(),
      'issued_date': issuedDate,
      if (dueDate != null && dueDate.trim().isNotEmpty)
        'due_date': dueDate.trim(),
      'recipient_name': recipientName.trim(),
      if (recipientAddress != null && recipientAddress.trim().isNotEmpty)
        'recipient_address': recipientAddress.trim(),
      if (receiptAmount != null && receiptAmount > 0)
        'receipt_amount': '$receiptAmount',
      'discount_percent': '$discountPercent',
      'tax_percent': '$taxPercent',
      'tax_amount': '$taxAmount',
      'status': status,
      if (paymentMethod != null && paymentMethod.trim().isNotEmpty)
        'payment_method': paymentMethod.trim(),
      if (billingCategory != null && billingCategory.trim().isNotEmpty)
        'billing_category': billingCategory.trim(),
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };
    for (var i = 0; i < customFields.length; i++) {
      final cf = customFields[i];
      fields['custom_fields[$i][label]'] = cf.label;
      fields['custom_fields[$i][type]'] = cf.type;
      fields['custom_fields[$i][options]'] = cf.options;
      fields['custom_fields[$i][value]'] = cf.value;
    }
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      fields['items[$i][item_type]'] = it.itemType;
      fields['items[$i][description]'] = it.description;
      fields['items[$i][qty]'] = '${it.isService ? 1 : it.qty}';
      fields['items[$i][unit]'] = it.isService ? '' : it.unit;
      fields['items[$i][unit_price]'] = '${it.unitPrice}';
    }
    for (var i = 0; i < customFields.length; i++) {
      final cf = customFields[i];
      fields['custom_fields[$i][label]'] = cf.label;
      fields['custom_fields[$i][type]'] = cf.type;
      fields['custom_fields[$i][options]'] = cf.options;
      fields['custom_fields[$i][value]'] = cf.value;
    }

    final files = <ApiFile>[
      if (signatureFilePath != null && signatureFilePath.trim().isNotEmpty)
        ApiFile(field: 'signature_file', path: signatureFilePath.trim()),
      if (legalisirFilePath != null && legalisirFilePath.trim().isNotEmpty)
        ApiFile(field: 'stamp_file', path: legalisirFilePath.trim()),
    ];

    final res = await AppServices.instance.apiClient.multipart(
      'POST',
      endpoint,
      fields: fields,
      files: files,
    );
    return CompanyDocumentEntity.fromJson(res.dataMap);
  }

  @override
  Future<({CompanyDocumentEntity document, String message})> togglePaid(
    int id,
  ) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    if (!await services.connectivity.checkOnline()) {
      final outcome = await services.outbox.submitOrQueue(
        kind: 'invoice.toggle_paid',
        entityType: 'invoice',
        operation: 'update',
        serverEntityId: '$id',
        label: 'Ubah status pembayaran invoice',
        method: 'PATCH',
        path: '/invoices/$id/toggle-paid',
      );
      if (outcome.status == EnqueueStatus.rejectedByServer) {
        throw ApiException(outcome.message);
      }
      throw const InvoiceOfflineQueuedException();
    }
    final res = await services.apiClient.patch('/invoices/$id/toggle-paid');
    return (
      document: CompanyDocumentEntity.fromJson(res.dataMap),
      message: res.message,
    );
  }

  @override
  Future<String> archiveToProject(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'invoice.archive',
      entityType: 'invoice',
      operation: 'update',
      serverEntityId: '$id',
      label: 'Arsipkan dokumen invoice',
      method: 'POST',
      path: '/invoices/$id/archive-to-project',
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<({CompanyDocumentEntity document, String message})> revokeDocument(
    int id, {
    String? reason,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final payload = <String, dynamic>{
      if (reason != null && reason.trim().isNotEmpty)
        'revocation_reason': reason.trim(),
    };
    if (!await services.connectivity.checkOnline()) {
      final outcome = await services.outbox.submitOrQueue(
        kind: 'invoice.revoke',
        entityType: 'invoice',
        operation: 'update',
        serverEntityId: '$id',
        label: 'Cabut invoice atau kwitansi',
        method: 'PATCH',
        path: '/invoices/$id/revoke',
        payload: payload,
      );
      if (outcome.status == EnqueueStatus.rejectedByServer) {
        throw ApiException(outcome.message);
      }
      throw const InvoiceOfflineQueuedException();
    }
    final res = await services.apiClient.patch(
      '/invoices/$id/revoke',
      body: payload,
    );
    return (
      document: CompanyDocumentEntity.fromJson(res.dataMap),
      message: res.message,
    );
  }

  @override
  Future<String> deleteDocument(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'invoice.delete',
      entityType: 'invoice',
      operation: 'delete',
      serverEntityId: '$id',
      label: 'Hapus dokumen invoice',
      method: 'DELETE',
      path: '/invoices/$id',
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }
}
