import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../domain/entities/progress_fetch_result.dart';
import '../../domain/repositories/progress_repository_contract.dart';
import '../data_sources/progress_local_data_source.dart';
import '../data_sources/progress_remote_data_source.dart';
import '../models/progress_report_model.dart';

class ProgressRepository implements ProgressRepositoryContract {
  final ProgressRemoteDataSource _remoteDataSource;
  final ProgressLocalDataSource _localDataSource;

  ProgressRepository({
    ProgressRemoteDataSource remoteDataSource =
        const ProgressRemoteDataSource(),
    ProgressLocalDataSource localDataSource = const ProgressLocalDataSource(),
  }) : _remoteDataSource = remoteDataSource,
       _localDataSource = localDataSource;

  @override
  Future<ProgressFetchResult> fetchReports({
    int? projectId,
    String search = '',
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final filtered = projectId != null || search.trim().isNotEmpty;
    try {
      final raw = await _remoteDataSource.fetchReports(
        projectId: projectId,
        search: search,
      );
      final items = raw
          .whereType<Map>()
          .map(
            (e) => ProgressReportModel.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
      if (!filtered) {
        await _localDataSource.cacheReports(raw);
      }
      return ProgressFetchResult(reports: items);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final raw = await _localDataSource.readCachedReports();
        if (raw != null) {
          var items = raw
              .whereType<Map>()
              .map(
                (e) =>
                    ProgressReportModel.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList();
          if (projectId != null) {
            items = items.where((r) => r.projectId == projectId).toList();
          }
          if (search.trim().isNotEmpty) {
            final q = search.trim().toLowerCase();
            items = items
                .where(
                  (r) =>
                      r.projectName.toLowerCase().contains(q) ||
                      r.description.toLowerCase().contains(q) ||
                      r.reporter.toLowerCase().contains(q),
                )
                .toList();
          }
          return ProgressFetchResult(reports: items, fromCache: true);
        }
      }
      rethrow;
    }
  }

  /// Kirim laporan progres proyek (otomatis masuk antrean Outbox jika offline/jaringan putus).
  @override
  Future<EnqueueOutcome> submitProgress({
    required int projectId,
    required String projectName,
    required int newProgress,
    required String notes,
    List<String> photoPaths = const [],
    List<ApiFile> photoFiles = const [],
  }) async {
    if (!AppServices.isInitialized) {
      return const EnqueueOutcome(
        EnqueueStatus.rejectedByServer,
        'Layanan aplikasi belum siap.',
      );
    }
    final files = photoFiles.isNotEmpty
        ? photoFiles.take(5).toList()
        : photoPaths
              .where((p) => p.trim().isNotEmpty)
              .take(5)
              .map((p) => ApiFile(field: 'photos[]', path: p))
              .toList();

    return AppServices.instance.outbox.submitOrQueue(
      kind: 'progress.create',
      label: 'Progres $newProgress% — $projectName',
      method: 'POST',
      path: '/projects/$projectId/progress',
      payload: {'progress': newProgress, 'notes': notes.trim()},
      files: files,
    );
  }
}
