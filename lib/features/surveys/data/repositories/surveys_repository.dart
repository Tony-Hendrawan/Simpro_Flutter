import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../models/survey_model.dart';

class SurveysFetchResult {
  final List<SurveyModel> surveys;
  final bool photoRequired;
  final bool fromCache;

  const SurveysFetchResult({
    required this.surveys,
    this.photoRequired = false,
    this.fromCache = false,
  });
}

class SurveysRepository {
  static const _cacheKeyList = 'surveys.list.all';
  static const _cacheKeyApprovals = 'surveys.approvals.all';

  Future<SurveysFetchResult> fetchSurveys({
    String status = '',
    String search = '',
    bool approvalsMode = false,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final endpoint = approvalsMode ? '/site-surveys/approvals' : '/site-surveys';
    final cacheKey = approvalsMode ? _cacheKeyApprovals : _cacheKeyList;
    final isFiltered =
        search.trim().isNotEmpty || (status.trim().isNotEmpty && status != 'all');

    try {
      final res = await services.apiClient.get(
        endpoint,
        query: {
          if (status.trim().isNotEmpty && status != 'all') 'status': status,
          if (approvalsMode && status == 'all') 'status': 'all',
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'per_page': 40,
        },
      );
      final items = res.dataList
          .whereType<Map>()
          .map((e) => SurveyModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final meta = res.meta ?? const <String, dynamic>{};
      final photoReq = meta['photo_required'] == true;

      if (!isFiltered) {
        await services.db.writeCache(cacheKey, {
          'items': res.dataList,
          'photo_required': photoReq,
        });
      }
      return SurveysFetchResult(
        surveys: items,
        photoRequired: photoReq,
      );
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheMap(cacheKey);
        if (cached != null) {
          var items = (cached['items'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => SurveyModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          if (status.trim().isNotEmpty && status != 'all') {
            items = items.where((s) => s.status == status).toList();
          }
          if (search.trim().isNotEmpty) {
            final q = search.trim().toLowerCase();
            items = items
                .where(
                  (s) =>
                      s.projectName.toLowerCase().contains(q) ||
                      s.surveyorName.toLowerCase().contains(q) ||
                      (s.soilType ?? '').toLowerCase().contains(q),
                )
                .toList();
          }
          return SurveysFetchResult(
            surveys: items,
            photoRequired: cached['photo_required'] == true,
            fromCache: true,
          );
        }
      }
      rethrow;
    }
  }

  /// Simpan/ajukan survei lokasi (otomatis masuk antrean offline jika tanpa internet).
  Future<EnqueueOutcome> createSurvey({
    required String label,
    int? projectId,
    String? newProjectName,
    double? areaSize,
    double? elevation,
    String? soilType,
    String? contour,
    String? accessibility,
    required String submitType, // 'draft' | 'pending'
    List<String> filePaths = const [],
    List<ApiFile> files = const [],
  }) async {
    if (!AppServices.isInitialized) {
      return const EnqueueOutcome(
        EnqueueStatus.rejectedByServer,
        'Layanan aplikasi belum siap.',
      );
    }
    final payload = <String, dynamic>{
      'project_id': ?projectId,
      if (projectId == null &&
          newProjectName != null &&
          newProjectName.trim().isNotEmpty)
        'new_project_name': newProjectName.trim(),
      'area_size': ?areaSize,
      'elevation': ?elevation,
      if (soilType != null && soilType.trim().isNotEmpty)
        'soil_type': soilType.trim(),
      if (contour != null && contour.trim().isNotEmpty)
        'contour': contour.trim(),
      if (accessibility != null && accessibility.trim().isNotEmpty)
        'accessibility': accessibility.trim(),
      'submit_type': submitType,
    };

    final resolvedFiles = files.isNotEmpty
        ? files.take(10).toList()
        : filePaths
            .where((p) => p.trim().isNotEmpty)
            .take(10)
            .map((p) => ApiFile(field: 'documents[]', path: p))
            .toList();

    return AppServices.instance.outbox.submitOrQueue(
      kind: submitType == 'pending' ? 'survey.submit' : 'survey.draft',
      label: label,
      method: 'POST',
      path: '/site-surveys',
      payload: payload,
      files: resolvedFiles,
    );
  }

  Future<String> submitDraft(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res =
        await AppServices.instance.apiClient.post('/site-surveys/$id/submit');
    return res.message;
  }

  Future<String> reviewSurvey({
    required int id,
    required String action, // 'start_review' | 'approve' | 'reject'
    String? reviewerNotes,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res = await AppServices.instance.apiClient.post(
      '/site-surveys/$id/review',
      body: {
        'action': action,
        if (reviewerNotes != null && reviewerNotes.trim().isNotEmpty)
          'reviewer_notes': reviewerNotes.trim(),
      },
    );
    return res.message;
  }
}
