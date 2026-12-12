import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../domain/entities/equipments_fetch_result.dart' as domain;
import '../../domain/repositories/equipments_repository_contract.dart';
import '../models/equipment_model.dart';

typedef EquipmentsFetchResult = domain.EquipmentsFetchResult;

class EquipmentsRepository implements EquipmentsRepositoryContract {
  static const _cacheEquipments = 'equipments.list';
  static const _cacheRentals = 'equipments.rentals';

  @override
  Future<EquipmentsFetchResult> fetchEquipments({
    String status = '',
    String search = '',
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final filtered = status.isNotEmpty || search.trim().isNotEmpty;
    try {
      final res = await services.apiClient.get(
        '/equipments',
        query: {
          if (status.isNotEmpty && status != 'all') 'status': status,
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'per_page': 60,
        },
      );
      final items = res.dataList
          .whereType<Map>()
          .map((e) => EquipmentModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final stats = res.meta?['stats'] is Map
          ? Map<String, dynamic>.from(res.meta!['stats'] as Map)
          : const <String, dynamic>{};

      if (!filtered) {
        await services.db.writeCache(_cacheEquipments, {
          'items': res.dataList,
          'stats': stats,
        });
      }
      return EquipmentsFetchResult(equipments: items, stats: stats);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheMap(_cacheEquipments);
        if (cached != null) {
          var items = (cached['items'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => EquipmentModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          if (status.isNotEmpty && status != 'all') {
            items = items.where((eq) => eq.status == status).toList();
          }
          if (search.trim().isNotEmpty) {
            final q = search.trim().toLowerCase();
            items = items
                .where(
                  (eq) =>
                      eq.name.toLowerCase().contains(q) ||
                      eq.code.toLowerCase().contains(q),
                )
                .toList();
          }
          return EquipmentsFetchResult(
            equipments: items,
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
  Future<List<EquipmentRentalModel>> fetchRentals() async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    try {
      final res = await services.apiClient.get(
        '/equipments/rentals',
        query: {'per_page': 40},
      );
      await services.db.writeCache(_cacheRentals, res.dataList);
      return res.dataList
          .whereType<Map>()
          .map(
            (e) => EquipmentRentalModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final raw = await services.db.readCacheList(_cacheRentals);
        if (raw != null) {
          return raw
              .whereType<Map>()
              .map(
                (e) =>
                    EquipmentRentalModel.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList();
        }
      }
      rethrow;
    }
  }

  @override
  Future<String> createEquipment(Map<String, dynamic> payload) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'equipment.create',
      entityType: 'equipment',
      operation: 'create',
      label: 'Tambah peralatan',
      method: 'POST',
      path: '/equipments',
      payload: payload,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<String> updateStatus({
    required int id,
    required String status,
    int? currentProjectId,
    String? condition,
    double? dailyCost,
    String? notes,
    bool allowWithoutDp = false,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final payload = <String, dynamic>{
      'status': status,
      'current_project_id': ?currentProjectId,
      'condition': ?condition,
      'daily_cost': ?dailyCost,
      if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      if (allowWithoutDp) 'allow_without_dp': true,
    };
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'equipment.status',
      entityType: 'equipment',
      operation: 'update',
      serverEntityId: '$id',
      label: 'Perbarui status peralatan',
      method: 'PATCH',
      path: '/equipments/$id/status',
      payload: payload,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<String> updateDetails({
    required int id,
    required Map<String, dynamic> payload,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'equipment.update',
      entityType: 'equipment',
      operation: 'update',
      serverEntityId: '$id',
      label: 'Perbarui peralatan',
      method: 'PUT',
      path: '/equipments/$id/details',
      payload: payload,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }
}
