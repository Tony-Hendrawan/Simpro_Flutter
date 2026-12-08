import '../../../material_requests/domain/entities/material_request_entity.dart';
import '../entities/material_transaction_entity.dart';
import '../entities/materials_catalog_result.dart';
import '../repositories/materials_repository_contract.dart';

class MaterialsDashboardData {
  final MaterialsCatalogResult? catalog;
  final List<MaterialRequestEntity>? projectItems;
  final List<MaterialTransactionEntity>? transactions;

  const MaterialsDashboardData({
    required this.catalog,
    required this.projectItems,
    required this.transactions,
  });
}

class GetMaterialsDashboardUseCase {
  final MaterialsRepositoryContract _repository;

  const GetMaterialsDashboardUseCase(this._repository);

  Future<MaterialsDashboardData> call({
    required String search,
    required String stockStatus,
  }) async {
    final catalogFuture = _repository
        .fetchCatalog(search: search, stockStatus: stockStatus)
        .then<MaterialsCatalogResult?>((value) => value)
        .catchError((Object _) => null);
    final projectFuture = _repository
        .fetchProjectItems(search: search)
        .then<List<MaterialRequestEntity>?>((value) => value)
        .catchError((Object _) => null);
    final transactionsFuture = _repository
        .fetchTransactions()
        .then<List<MaterialTransactionEntity>?>((value) => value)
        .catchError((Object _) => null);
    final catalog = await catalogFuture;
    final projects = await projectFuture;
    final transactions = await transactionsFuture;
    if (catalog == null && projects == null && transactions == null) {
      await _repository.fetchCatalog(search: search, stockStatus: stockStatus);
    }
    return MaterialsDashboardData(
      catalog: catalog,
      projectItems: projects,
      transactions: transactions,
    );
  }
}
