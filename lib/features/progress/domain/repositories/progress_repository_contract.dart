import '../../../../core/network/api_client.dart';
import '../../../../core/sync/outbox_service.dart';
import '../entities/progress_fetch_result.dart';

abstract interface class ProgressRepositoryContract {
  Future<ProgressFetchResult> fetchReports({
    int? projectId,
    String search = '',
  });

  Future<EnqueueOutcome> submitProgress({
    required int projectId,
    required String projectName,
    required int newProgress,
    required String notes,
    List<String> photoPaths = const [],
    List<ApiFile> photoFiles = const [],
  });
}
