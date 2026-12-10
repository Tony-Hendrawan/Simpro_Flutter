import '../entities/material_requests_fetch_result.dart';
import '../repositories/material_requests_repository_contract.dart';

class GetMaterialRequestsUseCase {
  final MaterialRequestsRepositoryContract _repository;

  const GetMaterialRequestsUseCase(this._repository);

  Future<MaterialRequestsFetchResult> call({
    String status = '',
    String search = '',
    bool approvalsMode = false,
  }) {
    return _repository.getRequests(
      status: status,
      search: search,
      approvalsMode: approvalsMode,
    );
  }
}
