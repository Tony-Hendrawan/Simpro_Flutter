import '../entities/reports_metadata_entity.dart';
import '../repositories/reports_repository_contract.dart';

class GetReportsMetadataUseCase {
  final ReportsRepositoryContract _repository;

  const GetReportsMetadataUseCase(this._repository);

  Future<ReportsMetadataEntity?> readCached() {
    return _repository.readCachedMetadata();
  }

  Future<ReportsMetadataEntity> call() => _repository.fetchMetadata();
}
