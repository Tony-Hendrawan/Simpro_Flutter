import '../entities/progress_fetch_result.dart';
import '../repositories/progress_repository_contract.dart';

class GetProgressReportsUseCase {
  final ProgressRepositoryContract repository;

  const GetProgressReportsUseCase(this.repository);

  Future<ProgressFetchResult> call({int? projectId, String search = ''}) {
    return repository.fetchReports(projectId: projectId, search: search);
  }
}
