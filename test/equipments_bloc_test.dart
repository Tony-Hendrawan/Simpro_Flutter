import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/features/equipments/domain/entities/equipment_entity.dart';
import 'package:simpro/features/equipments/domain/entities/equipment_rental_entity.dart';
import 'package:simpro/features/equipments/domain/entities/equipments_fetch_result.dart';
import 'package:simpro/features/equipments/domain/repositories/equipments_repository_contract.dart';
import 'package:simpro/features/equipments/domain/use_cases/get_equipment_rentals_use_case.dart';
import 'package:simpro/features/equipments/domain/use_cases/get_equipments_use_case.dart';
import 'package:simpro/features/equipments/presentation/blocs/equipments_bloc.dart';

class _FakeEquipmentsRepo implements EquipmentsRepositoryContract {
  @override
  Future<EquipmentsFetchResult> fetchEquipments({
    String status = '',
    String search = '',
  }) async {
    return const EquipmentsFetchResult(
      equipments: [
        EquipmentEntity(
          id: 1,
          code: 'EQ-0001',
          name: 'Excavator Mini',
          status: 'tersedia',
          condition: 'Baik',
          dailyCost: 1500000,
        ),
      ],
    );
  }

  @override
  Future<List<EquipmentRentalEntity>> fetchRentals() async => const [];

  @override
  Future<String> createEquipment(Map<String, dynamic> payload) {
    throw UnimplementedError();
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
  }) {
    throw UnimplementedError();
  }

  @override
  Future<String> updateDetails({
    required int id,
    required Map<String, dynamic> payload,
  }) {
    throw UnimplementedError();
  }
}

void main() {
  test('EquipmentsBloc loads equipments and rentals', () async {
    final repo = _FakeEquipmentsRepo();
    final bloc = EquipmentsBloc(
      getEquipmentsUseCase: GetEquipmentsUseCase(repo),
      getRentalsUseCase: GetEquipmentRentalsUseCase(repo),
    );
    addTearDown(bloc.close);

    final state = await bloc.load(status: '', search: '');
    expect(state.loading, isFalse);
    expect(state.equipments.length, 1);
    expect(state.equipments.first.code, 'EQ-0001');
    expect(state.rentals, isEmpty);
  });
}
