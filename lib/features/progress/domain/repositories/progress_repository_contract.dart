import '../entities/progress_fetch_result.dart';

abstract interface class ProgressRepositoryContract {
  Future<ProgressFetchResult> fetchReports({
    int? projectId,
    String search = '',
  });
}
