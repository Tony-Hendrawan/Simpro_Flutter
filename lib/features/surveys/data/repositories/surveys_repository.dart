import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../models/survey_model.dart';
import '../../domain/entities/survey_attachment.dart';
import '../../domain/entities/survey_entity.dart';
import '../../domain/entities/survey_mutation_result.dart';
import '../../domain/entities/survey_submission.dart';
import '../../domain/entities/surveys_fetch_result.dart';
import '../../domain/repositories/surveys_repository_contract.dart';

class SurveysRepository implements SurveysRepositoryContract {
  static const _cacheKeyList = 'surveys.list.all';
  static const _cacheKeyApprovals = 'surveys.approvals.all';

  @override
  Future<SurveysFetchResult> fetchSurveys({
    String status = '',
    String search = '',
    bool approvalsMode = false,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final endpoint = approvalsMode
        ? '/site-surveys/approvals'
        : '/site-surveys';
    final cacheKey = approvalsMode ? _cacheKeyApprovals : _cacheKeyList;
    final isFiltered =
        search.trim().isNotEmpty ||
        (status.trim().isNotEmpty && status != 'all');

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
      return SurveysFetchResult(surveys: items, photoRequired: photoReq);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheMap(cacheKey);
        if (cached != null) {
          var items = (cached['items'] as List? ?? const [])
              .whereType<Map>()
              .map((e) => SurveyModel.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          if (status.trim().isNotEmpty && status != 'all') {
            items = approvalsMode && status == 'pending'
                ? items
                      .where(
                        (s) => s.status == 'pending' || s.status == 'review',
                      )
                      .toList()
                : items.where((s) => s.status == status).toList();
          }
          if (search.trim().isNotEmpty) {
            final q = search.trim().toLowerCase();
            items = items
                .where(
                  (s) =>
                      s.projectName.toLowerCase().contains(q) ||
                      s.surveyorName.toLowerCase().contains(q) ||
                      (s.soilType ?? '').toLowerCase().contains(q) ||
                      (s.contour ?? '').toLowerCase().contains(q) ||
                      (s.accessibility ?? '').toLowerCase().contains(q),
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

  /// Muat detail survei (`GET /site-surveys/{id}`), sekaligus menandai notifikasi terkait sebagai dibaca.
  @override
  Future<SurveyEntity> fetchSurveyDetail(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res = await AppServices.instance.apiClient.get('/site-surveys/$id');
    return SurveyModel.fromJson(res.dataMap);
  }

  /// Helper pemetaan payload + berkas dokumen untuk create & update survei.
  Map<String, dynamic> _buildSurveyPayload(SurveySubmission submission) {
    return <String, dynamic>{
      'project_id': ?submission.projectId,
      if (submission.projectId == null &&
          submission.newProjectName != null &&
          submission.newProjectName!.trim().isNotEmpty)
        'new_project_name': submission.newProjectName!.trim(),
      'area_size': ?submission.areaSize,
      'elevation': ?submission.elevation,
      if (submission.soilType != null && submission.soilType!.trim().isNotEmpty)
        'soil_type': submission.soilType!.trim(),
      if (submission.contour != null && submission.contour!.trim().isNotEmpty)
        'contour': submission.contour!.trim(),
      if (submission.accessibility != null &&
          submission.accessibility!.trim().isNotEmpty)
        'accessibility': submission.accessibility!.trim(),
      'submit_type': ?submission.submitType,
      if (submission.instantClientName != null &&
          submission.instantClientName!.trim().isNotEmpty)
        'instant_client_name': submission.instantClientName!.trim(),
      if (submission.instantClientPhone != null &&
          submission.instantClientPhone!.trim().isNotEmpty)
        'instant_client_phone': submission.instantClientPhone!.trim(),
      if (submission.instantLocation != null &&
          submission.instantLocation!.trim().isNotEmpty)
        'instant_location': submission.instantLocation!.trim(),
    };
  }

  List<ApiFile> _resolveSurveyFiles(List<SurveyAttachment> files) {
    return files
        .take(10)
        .map(
          (file) => ApiFile(
            field: file.field,
            path: file.path,
            filename: file.filename,
            bytes: file.bytes,
          ),
        )
        .toList();
  }

  SurveyMutationResult _toDomainOutcome(EnqueueOutcome outcome) {
    return SurveyMutationResult(
      status: switch (outcome.status) {
        EnqueueStatus.syncedImmediately =>
          SurveyMutationStatus.syncedImmediately,
        EnqueueStatus.queuedOffline => SurveyMutationStatus.queuedOffline,
        EnqueueStatus.rejectedByServer => SurveyMutationStatus.rejectedByServer,
      },
      message: outcome.message,
      isPayloadTooLarge: outcome.isPayloadTooLarge,
    );
  }

  /// Simpan/ajukan survei lokasi (otomatis masuk antrean offline jika tanpa internet).
  @override
  Future<SurveyMutationResult> createSurvey(SurveySubmission submission) async {
    if (!AppServices.isInitialized) {
      return const SurveyMutationResult(
        status: SurveyMutationStatus.rejectedByServer,
        message: 'Layanan aplikasi belum siap.',
      );
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: submission.submitType == 'pending'
          ? 'survey.submit'
          : 'survey.draft',
      label: submission.label,
      method: 'POST',
      path: '/site-surveys',
      payload: _buildSurveyPayload(submission),
      files: _resolveSurveyFiles(submission.attachments),
    );
    return _toDomainOutcome(outcome);
  }

  /// Perbarui draf / survei yang dikembalikan untuk revisi (`PUT /site-surveys/{id}`).
  @override
  Future<SurveyMutationResult> updateSurvey(
    int id,
    SurveySubmission submission,
  ) async {
    if (!AppServices.isInitialized) {
      return const SurveyMutationResult(
        status: SurveyMutationStatus.rejectedByServer,
        message: 'Layanan aplikasi belum siap.',
      );
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'survey.update',
      label: submission.label,
      method: 'PUT',
      path: '/site-surveys/$id',
      payload: _buildSurveyPayload(submission),
      files: _resolveSurveyFiles(submission.attachments),
    );
    return _toDomainOutcome(outcome);
  }

  @override
  Future<SurveyMutationResult> submitDraft(
    int id, {
    required String label,
  }) async {
    if (!AppServices.isInitialized) {
      return const SurveyMutationResult(
        status: SurveyMutationStatus.rejectedByServer,
        message: 'Layanan aplikasi belum siap.',
      );
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'survey.submit_existing',
      label: label,
      method: 'POST',
      path: '/site-surveys/$id/submit',
    );
    return _toDomainOutcome(outcome);
  }

  @override
  Future<String> deleteSurvey(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'survey.delete',
      entityType: 'survey',
      operation: 'delete',
      serverEntityId: '$id',
      label: 'Hapus survei lokasi',
      method: 'DELETE',
      path: '/site-surveys/$id',
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  @override
  Future<String> reviewSurvey({
    required int id,
    required String action, // 'start_review' | 'approve' | 'reject'
    String? reviewerNotes,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final payload = <String, dynamic>{
      'action': action,
      if (reviewerNotes != null && reviewerNotes.trim().isNotEmpty)
        'reviewer_notes': reviewerNotes.trim(),
    };
    final outcome = await AppServices.instance.outbox.submitOrQueue(
      kind: 'survey.review',
      entityType: 'survey',
      operation: 'review',
      serverEntityId: '$id',
      label: 'Tinjau survei lokasi',
      method: 'POST',
      path: '/site-surveys/$id/review',
      payload: payload,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    return outcome.message;
  }

  Future<bool> updatePhotoRequired(bool required) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res = await AppServices.instance.apiClient.post(
      '/site-surveys/photo-setting',
      body: {'photo_required': required},
    );
    final data = res.dataMap;
    return data['photo_required'] == true || required;
  }
}
