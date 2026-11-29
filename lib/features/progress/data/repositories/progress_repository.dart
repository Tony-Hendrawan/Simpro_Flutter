import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../models/progress_report_model.dart';

class ProgressFetchResult {
  final List<ProgressReportModel> reports;
  final bool fromCache;

  const ProgressFetchResult({required this.reports, this.fromCache = false});
}

class ProgressRepository {
  static const _cacheKey = 'progress.list.all';

  Future<ProgressFetchResult> fetchReports({
    int? projectId,
    String search = '',
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final filtered = projectId != null || search.trim().isNotEmpty;
    try {
      final res = await services.apiClient.get(
        '/progress',
        query: {
          'project_id': ?projectId,
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'per_page': 30,
        },
      );
      final items = res.dataList
          .whereType<Map>()
          .map((e) => ProgressReportModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (!filtered) {
        await services.db.writeCache(_cacheKey, res.dataList);
      }
      return ProgressFetchResult(reports: items);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final raw = await services.db.readCacheList(_cacheKey);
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
      payload: {
        'progress': newProgress,
        'notes': notes.trim(),
      },
      files: files,
    );
  }
}
