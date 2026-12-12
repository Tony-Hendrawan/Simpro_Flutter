import '../entities/equipment_rental_entity.dart';
import '../entities/equipments_fetch_result.dart';

abstract interface class EquipmentsRepositoryContract {
  Future<EquipmentsFetchResult> fetchEquipments({
    String status = '',
    String search = '',
  });

  Future<List<EquipmentRentalEntity>> fetchRentals();

  Future<String> createEquipment(Map<String, dynamic> payload);

  Future<String> updateStatus({
    required int id,
    required String status,
    int? currentProjectId,
    String? condition,
    double? dailyCost,
    String? notes,
    bool allowWithoutDp = false,
  });

  Future<String> updateDetails({
    required int id,
    required Map<String, dynamic> payload,
  });
}
