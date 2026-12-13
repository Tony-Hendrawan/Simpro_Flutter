import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../models/material_request_model.dart';
import '../../domain/entities/material_requests_fetch_result.dart' as domain;
import '../../domain/repositories/material_requests_repository_contract.dart';

class CatalogOptionsData {
  final List<Map<String, dynamic>> warehouseMaterials;
  final List<Map<String, dynamic>> availableEquipments;
  final List<Map<String, dynamic>> projects;
  final List<String> knownUnits;

  const CatalogOptionsData({
    this.warehouseMaterials = const [],
    this.availableEquipments = const [],
    this.projects = const [],
    this.knownUnits = const ['Sak', 'Kg', 'Batang', 'Pcs', 'M3', 'Unit'],
  });

  factory CatalogOptionsData.fromMap(Map<String, dynamic> map) {
    return CatalogOptionsData(
      warehouseMaterials: (map['warehouse_materials'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      availableEquipments: (map['available_equipments'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      projects: (map['projects'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      knownUnits: (map['known_units'] as List? ?? const [])
          .map((e) => '$e')
          .toList(),
    );
  }
}

class MaterialRequestsFetchResult {
  final List<MaterialRequestModel> requests;
  final Map<String, dynamic> stats;
  final bool fromCache;

  const MaterialRequestsFetchResult({
    required this.requests,
    this.stats = const {},
    this.fromCache = false,
  });
}

class MaterialRequestsRepository implements MaterialRequestsRepositoryContract {
  static const _cacheRequests = 'material_requests.list';
  static const _cacheOptions = 'materials.catalog_options';

  Future<MaterialRequestsFetchResult> fetchRequests({
    String status = '',
    String search = '',
    bool approvalsMode = false,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final filtered =
        search.trim().isNotEmpty ||
        (status.trim().isNotEmpty && status != 'all');
    try {
      final res = await services.apiClient.get(
        '/material-requests',
        query: {
          if (approvalsMode) 'mode': 'approvals',
          if (status.trim().isNotEmpty && status != 'all') 'status': status,
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'per_page': 100,
        },
      );
      final items = res.dataList
          .whereType<Map>()
          .map(
            (e) => MaterialRequestModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
      final stats = res.meta?['stats'] is Map
          ? Map<String, dynamic>.from(res.meta!['stats'] as Map)
          : const <String, dynamic>{};

      if (!filtered && !approvalsMode) {
        await services.db.writeCache(_cacheRequests, {
          'items': res.dataList,
          'stats': stats,
        });
      }
      return MaterialRequestsFetchResult(requests: items, stats: stats);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheMap(_cacheRequests);
        if (cached != null) {
          var items = (cached['items'] as List? ?? const [])
              .whereType<Map>()
              .map(
                (e) =>
                    MaterialRequestModel.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList();
          if (status == 'needs_nota') {
            items = items
                .where(
                  (r) =>
                      (r.status == 'approved' || r.status == 'delivered') &&
                      !r.hasPurchaseNota,
                )
                .toList();
          } else if (status.trim().isNotEmpty && status != 'all') {
            items = items.where((r) => r.status == status).toList();
          }
          if (search.trim().isNotEmpty) {
            final q = search.trim().toLowerCase();
            items = items
                .where(
                  (r) =>
                      r.materialName.toLowerCase().contains(q) ||
                      r.projectName.toLowerCase().contains(q),
                )
                .toList();
          }
          return MaterialRequestsFetchResult(
            requests: items,
            stats: cached['stats'] is Map
                ? Map<String, dynamic>.from(cached['stats'] as Map)
                : const {},
            fromCache: true,
          );
        }
      }
      rethrow;
    }
  }

  @override
  Future<domain.MaterialRequestsFetchResult> getRequests({
    String status = '',
    String search = '',
    bool approvalsMode = false,
  }) async {
    final result = await fetchRequests(
      status: status,
      search: search,
      approvalsMode: approvalsMode,
    );
    return domain.MaterialRequestsFetchResult(
      requests: result.requests,
      stats: result.stats,
      fromCache: result.fromCache,
    );
  }

  Future<CatalogOptionsData> fetchCatalogOptions() async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    try {
      final res = await services.apiClient.get('/materials/catalog-options');
      await services.db.writeCache(_cacheOptions, res.dataMap);
      return CatalogOptionsData.fromMap(res.dataMap);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheMap(_cacheOptions);
        if (cached != null) return CatalogOptionsData.fromMap(cached);
      }
      rethrow;
    }
  }

  /// Buat pengajuan material baru (otomatis masuk Outbox jika sedang offline).
  Future<EnqueueOutcome> createRequest({
    required String label,
    required Map<String, dynamic> payload,
  }) async {
    if (!AppServices.isInitialized) {
      return const EnqueueOutcome(
        EnqueueStatus.rejectedByServer,
        'Layanan aplikasi belum siap.',
      );
    }
    return AppServices.instance.outbox.submitOrQueue(
      kind: 'material_request.create',
      label: label,
      method: 'POST',
      path: '/material-requests',
      payload: payload,
    );
  }

  Future<String> updateStatus({
    required int id,
    required String status, // 'approved' | 'rejected' | 'delivered'
    double? pricePerUnit,
    String? paymentMethod,
    String? paymentReference,
    String? paymentProofPath,
    ApiFile? paymentProofFile,
    bool allowWithoutDp = false,
    String? rejectionReason,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final body = <String, dynamic>{
      'status': status,
      'price_per_unit': ?pricePerUnit,
      'payment_method': ?paymentMethod,
      if (paymentReference != null && paymentReference.trim().isNotEmpty)
        'payment_reference': paymentReference.trim(),
      if (allowWithoutDp) 'allow_without_dp': '1',
      if (rejectionReason != null && rejectionReason.trim().isNotEmpty)
        'rejection_reason': rejectionReason.trim(),
    };
    final files = paymentProofFile != null
        ? [paymentProofFile]
        : ((paymentProofPath != null && paymentProofPath.isNotEmpty)
              ? [ApiFile(field: 'payment_proof', path: paymentProofPath)]
              : const <ApiFile>[]);

    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'material_request.status',
      entityType: 'material_request',
      operation: 'update',
      serverEntityId: '$id',
      label: 'Perbarui status pengajuan material',
      method: 'PATCH',
      path: '/material-requests/$id/status',
      payload: body,
      files: files,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  Future<String> uploadProof({
    required int id,
    String filePath = '',
    ApiFile? proofFile,
    String? paymentReference,
    void Function(int sent, int total)? onProgress,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final resolved = proofFile ?? ApiFile(field: 'proof', path: filePath);
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'material_request.upload_proof',
      entityType: 'material_request',
      operation: 'upload',
      serverEntityId: '$id',
      label: 'Unggah bukti pembayaran material',
      method: 'POST',
      path: '/material-requests/$id/upload-proof',
      payload: {
        if (paymentReference != null && paymentReference.trim().isNotEmpty)
          'payment_reference': paymentReference.trim(),
      },
      files: [resolved],
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }
}
