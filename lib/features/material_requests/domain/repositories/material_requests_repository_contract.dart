import '../entities/material_requests_fetch_result.dart';

abstract interface class MaterialRequestsRepositoryContract {
  Future<MaterialRequestsFetchResult> getRequests({
    String status = '',
    String search = '',
    bool approvalsMode = false,
  });
}
