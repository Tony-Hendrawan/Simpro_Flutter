import '../../../material_requests/domain/entities/material_request_entity.dart';
import '../entities/material_attachment.dart';
import '../entities/material_entity.dart';
import '../entities/material_transaction_entity.dart';
import '../entities/materials_catalog_result.dart';

abstract interface class MaterialsRepositoryContract {
  Future<MaterialsCatalogResult> fetchCatalog({
    String search = '',
    String stockStatus = '',
  });
  Future<List<MaterialRequestEntity>> fetchProjectItems({String search = ''});
  Future<List<MaterialTransactionEntity>> fetchTransactions({String type = ''});
  Future<MaterialEntity> createCatalog(Map<String, dynamic> payload);
  Future<MaterialEntity> updateCatalog(int id, Map<String, dynamic> payload);
  Future<String> returnProjectLeftover({
    required int materialRequestId,
    required int quantity,
    String? notes,
  });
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
  });
}
