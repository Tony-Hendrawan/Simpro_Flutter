import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/entities/company_document_entity.dart';
import '../../domain/entities/invoice_project_autofill.dart';
import '../../domain/entities/invoices_fetch_result.dart' as domain;
import '../../domain/repositories/invoices_repository_contract.dart';

typedef InvoicesFetchResult = domain.InvoicesFetchResult;

class InvoicesRepository implements InvoicesRepositoryContract {
  static const _cacheKey = 'invoices.list';

  static const Map<String, String> defaultTypeLabels = {
    'invoice': 'Invoice',
    'receipt': 'Kwitansi',
    'sph': 'Surat Penawaran Harga',
    'spk': 'Surat Perintah Kerja',
    'surat_jalan': 'Surat Jalan',
    'ba_survei': 'Berita Acara Survei',
    'ba_progress': 'Berita Acara Progres',
    'bast': 'Berita Acara Serah Terima',
    'surat_resmi': 'Surat Resmi',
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

    return InvoiceProjectAutofill(byProject: map, nextNumbers: nextNumbers);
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
    String? documentNumber,
    String? subject,
    required String issuedDate,
    String? dueDate,
    required String recipientName,
    String? recipientAddress,
    required List<CompanyDocumentItemEntity> items,
    double taxAmount = 0,
    String status = 'unpaid',
    String? notes,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res = await AppServices.instance.apiClient.post(
      '/invoices',
      body: {
        'document_type': documentType,
        'project_id': ?projectId,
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
        'tax_amount': taxAmount,
        'status': status,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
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
    final res = await AppServices.instance.apiClient.patch(
      '/invoices/$id/toggle-paid',
    );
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
    final res = await AppServices.instance.apiClient.post(
      '/invoices/$id/archive-to-project',
    );
    return res.message;
  }

  @override
  Future<({CompanyDocumentEntity document, String message})> revokeDocument(
    int id, {
    String? reason,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res = await AppServices.instance.apiClient.patch(
      '/invoices/$id/revoke',
      body: {
        if (reason != null && reason.trim().isNotEmpty)
          'revocation_reason': reason.trim(),
      },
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
    final res = await AppServices.instance.apiClient.delete('/invoices/$id');
    return res.message;
  }
}
