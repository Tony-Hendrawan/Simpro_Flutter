import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../../material_requests/data/models/material_request_model.dart';
import '../../domain/entities/material_attachment.dart';
import '../../domain/entities/materials_catalog_result.dart';
import '../../domain/repositories/materials_repository_contract.dart';
import '../models/material_model.dart';

class MaterialsRepository implements MaterialsRepositoryContract {
  static const _cacheCatalog = 'materials.catalog';
  static const _cacheProjectItems = 'materials.project_items';
  static const _cacheTransactions = 'materials.transactions';

  @override
  Future<MaterialsCatalogResult> fetchCatalog({
    String search = '',
    String stockStatus = '',
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final filtered = search.trim().isNotEmpty || stockStatus.trim().isNotEmpty;
    try {
      final res = await services.apiClient.get(
        '/materials',
        query: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          if (stockStatus.trim().isNotEmpty) 'stock_status': stockStatus,
          'per_page': 100,
        },
      );
      final items = res.dataList
          .whereType<Map>()
          .map((e) => MaterialModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final meta = res.meta ?? const <String, dynamic>{};
      final units = (meta['known_units'] as List? ?? const [])
          .map((e) => '$e')
          .toList();
      final stats = meta['stats'] is Map
          ? Map<String, dynamic>.from(meta['stats'] as Map)
          : const <String, dynamic>{};

      if (!filtered) {
        await services.db.writeCache(_cacheCatalog, {
          'items': res.dataList,
          'units': units,
          'stats': stats,
        });
      }
      return MaterialsCatalogResult(
        materials: items,
        knownUnits: units,
        stats: stats,
      );
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheMap(_cacheCatalog);
        if (cached != null) {
          var items = (cached['items'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => MaterialModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          if (stockStatus == 'low') {
            items = items
                .where((m) => m.stock > 0 && m.stock <= m.minimumStock)
                .toList();
          } else if (stockStatus == 'out') {
            items = items.where((m) => m.stock <= 0).toList();
          } else if (stockStatus == 'safe') {
            items = items
                .where((m) => m.stock > 0 && m.stock > m.minimumStock)
                .toList();
          }
          if (search.trim().isNotEmpty) {
            final q = search.trim().toLowerCase();
            items = items
                .where((m) => m.name.toLowerCase().contains(q))
                .toList();
          }
          return MaterialsCatalogResult(
            materials: items,
            knownUnits: (cached['units'] as List? ?? const [])
                .map((e) => '$e')
                .toList(),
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
  Future<MaterialModel> createCatalog(Map<String, dynamic> payload) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    try {
      if (await services.connectivity.checkOnline()) {
        final res = await services.apiClient.post('/materials', body: payload);
        final model = MaterialModel.fromJson(res.dataMap);
        await _upsertCatalogCache(model);
        return model;
      }
    } on ApiException catch (e) {
      if (!e.isRetryable) rethrow;
    }
    final localId = -DateTime.now().microsecondsSinceEpoch;
    final model = _localMaterial(localId, payload);
    final outcome = await services.outbox.submitOrQueue(
      kind: 'material.catalog.create',
      entityType: 'material',
      operation: 'create',
      localEntityId: '$localId',
      label: 'Tambah material',
      method: 'POST',
      path: '/materials',
      payload: payload,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    await _upsertCatalogCache(model);
    return model;
  }

  @override
  Future<MaterialModel> updateCatalog(
    int id,
    Map<String, dynamic> payload,
  ) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final path = '/materials/$id';
    try {
      if (await services.connectivity.checkOnline()) {
        final res = await services.apiClient.put(path, body: payload);
        final model = MaterialModel.fromJson(res.dataMap);
        await _upsertCatalogCache(model);
        return model;
      }
    } on ApiException catch (e) {
      if (!e.isRetryable) rethrow;
    }
    final model = _localMaterial(id, payload);
    final outcome = await services.outbox.submitOrQueue(
      kind: 'material.catalog.update',
      entityType: 'material',
      operation: 'update',
      serverEntityId: '$id',
      label: 'Perbarui material',
      method: 'PUT',
      path: path,
      payload: payload,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    await _upsertCatalogCache(model);
    return model;
  }

  MaterialModel _localMaterial(int id, Map<String, dynamic> payload) {
    return MaterialModel(
      id: id,
      name: payload['name']?.toString() ?? '-',
      catalogScope: payload['catalog_scope']?.toString() ?? 'warehouse',
      stock: (payload['stock'] as num?)?.toDouble() ?? 0,
      minimumStock: (payload['minimum_stock'] as num?)?.toDouble() ?? 0,
      pricePerUnit: (payload['price_per_unit'] as num?)?.toDouble() ?? 0,
      unit: payload['unit']?.toString() ?? 'Pcs',
      specification: payload['specification']?.toString(),
      supplier: payload['supplier']?.toString(),
      rentalPricePerUnit: (payload['rental_price_per_unit'] as num?)
          ?.toDouble(),
    );
  }

  Future<void> _upsertCatalogCache(MaterialModel model) async {
    final services = AppServices.instance;
    final cached = await services.db.readCacheMap(_cacheCatalog);
    final items = (cached?['items'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((e) => (e['id'] as num?)?.toInt() != model.id)
        .toList();
    items.add({
      'id': model.id,
      'name': model.name,
      'catalog_scope': model.catalogScope,
      'stock': model.stock,
      'minimum_stock': model.minimumStock,
      'price_per_unit': model.pricePerUnit,
      'unit': model.unit,
      'specification': model.specification,
      'supplier': model.supplier,
      'rental_price_per_unit': model.rentalPricePerUnit,
    });
    await services.db.writeCache(_cacheCatalog, {
      'items': items,
      'units': cached?['units'] ?? const [],
      'stats': cached?['stats'] ?? const {},
    });
  }

  @override
  Future<List<MaterialRequestModel>> fetchProjectItems({
    String search = '',
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    try {
      final res = await services.apiClient.get(
        '/materials/project-items',
        query: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'per_page': 60,
        },
      );
      if (search.trim().isEmpty) {
        await services.db.writeCache(_cacheProjectItems, res.dataList);
      }
      return res.dataList
          .whereType<Map>()
          .map(
            (e) => MaterialRequestModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final raw = await services.db.readCacheList(_cacheProjectItems);
        if (raw != null) {
          var items = raw
              .whereType<Map>()
              .map(
                (e) =>
                    MaterialRequestModel.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList();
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
          return items;
        }
      }
      rethrow;
    }
  }

  @override
  Future<String> returnProjectLeftover({
    required int materialRequestId,
    required int quantity,
    String? notes,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final payload = <String, dynamic>{
      'quantity': quantity,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
    };
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'material.leftover.return',
      entityType: 'material_request',
      operation: 'update',
      serverEntityId: '$materialRequestId',
      label: 'Kembalikan sisa material',
      method: 'POST',
      path: '/materials/project-items/$materialRequestId/return-to-warehouse',
      payload: payload,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<List<MaterialTransactionModel>> fetchTransactions({
    String type = '',
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    try {
      final res = await services.apiClient.get(
        '/materials/transactions',
        query: {if (type.isNotEmpty) 'type': type, 'per_page': 40},
      );
      if (type.isEmpty) {
        await services.db.writeCache(_cacheTransactions, res.dataList);
      }
      return res.dataList
          .whereType<Map>()
          .map(
            (e) =>
                MaterialTransactionModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final raw = await services.db.readCacheList(_cacheTransactions);
        if (raw != null) {
          var items = raw
              .whereType<Map>()
              .map(
                (e) => MaterialTransactionModel.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList();
          if (type.trim().isNotEmpty) {
            items = items.where((t) => t.type == type.trim()).toList();
          }
          return items;
        }
      }
      rethrow;
    }
  }

  @override
  Future<String> recordTransaction({
    required int materialId,
    required String type,
    required int quantity,
    required String transactionDate,
    String? supplier,
    int? projectId,
    String? deliveryOrderPath,
    MaterialAttachment? deliveryOrderFile,
    bool skipFinanceCharge = false,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final fields = <String, String>{
      'material_id': '$materialId',
      'type': type,
      'quantity': '$quantity',
      'transaction_date': transactionDate,
      if (supplier != null && supplier.trim().isNotEmpty)
        'supplier': supplier.trim(),
      if (projectId != null) 'project_id': '$projectId',
      if (skipFinanceCharge) 'skip_finance_charge': '1',
    };
    final files = deliveryOrderFile != null
        ? [
            ApiFile(
              field: 'delivery_order_path',
              path: deliveryOrderFile.path,
              filename: deliveryOrderFile.filename,
              bytes: deliveryOrderFile.bytes,
            ),
          ]
        : ((deliveryOrderPath != null && deliveryOrderPath.isNotEmpty)
              ? [ApiFile(field: 'delivery_order_path', path: deliveryOrderPath)]
              : const <ApiFile>[]);

    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'material.transaction.create',
      entityType: 'material_transaction',
      operation: 'create',
      label: 'Catat transaksi material',
      method: 'POST',
      path: '/materials/transactions',
      payload: fields,
      files: files,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }
}
