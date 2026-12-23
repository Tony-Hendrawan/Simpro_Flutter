import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/features/material_requests/domain/entities/material_request_entity.dart';
import 'package:simpro/features/materials/domain/entities/material_attachment.dart';
import 'package:simpro/features/materials/domain/entities/material_entity.dart';
import 'package:simpro/features/materials/domain/entities/material_transaction_entity.dart';
import 'package:simpro/features/materials/domain/entities/materials_catalog_result.dart';
import 'package:simpro/features/materials/domain/repositories/materials_repository_contract.dart';
import 'package:simpro/features/materials/domain/use_cases/get_materials_dashboard_use_case.dart';
import 'package:simpro/features/materials/presentation/blocs/materials_bloc.dart';

class _FakeMaterialsRepo implements MaterialsRepositoryContract {
  @override
  Future<MaterialsCatalogResult> fetchCatalog({
    String search = '',
    String stockStatus = '',
  }) async {
    return const MaterialsCatalogResult(
      materials: [
        MaterialEntity(
          id: 1,
          name: 'Semen Gresik',
          unit: 'Sak',
          stock: 20,
          minimumStock: 5,
          pricePerUnit: 65000,
        ),
      ],
      knownUnits: ['Sak'],
      stats: {'total_items': 1},
    );
  }

  @override
  Future<List<MaterialRequestEntity>> fetchProjectItems({
    String search = '',
  }) async => const [];

  @override
  Future<List<MaterialTransactionEntity>> fetchTransactions({
    String type = '',
  }) async => const [];

  @override
  Future<MaterialEntity> createCatalog(Map<String, dynamic> payload) {
    throw UnimplementedError();
  }

  @override
  Future<MaterialEntity> updateCatalog(int id, Map<String, dynamic> payload) {
    throw UnimplementedError();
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
  }) {
    throw UnimplementedError();
  }

  @override
  Future<String> returnProjectLeftover({
    required int materialRequestId,
    required int quantity,
    String? notes,
  }) {
    throw UnimplementedError();
  }
}

void main() {
  test('MaterialsBloc loads catalog, project items, and transactions', () async {
    final repo = _FakeMaterialsRepo();
    final bloc = MaterialsBloc(
      getDashboardUseCase: GetMaterialsDashboardUseCase(repo),
    );
    addTearDown(bloc.close);

    final state = await bloc.load(search: '', stockStatus: '');
    expect(state.loading, isFalse);
    expect(state.materials.length, 1);
    expect(state.materials.first.name, 'Semen Gresik');
    expect(state.knownUnits, ['Sak']);
  });
}
