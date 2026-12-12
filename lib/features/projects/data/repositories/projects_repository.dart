import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../models/project_model.dart';
import '../../domain/entities/projects_fetch_result.dart' as domain;
import '../../domain/entities/project_entity.dart';
import '../../domain/entities/project_submission.dart';
import '../../domain/repositories/projects_repository_contract.dart';

class ProjectsFetchResult {
  final List<ProjectModel> projects;
  final bool fromCache;

  const ProjectsFetchResult({required this.projects, this.fromCache = false});
}

class ProjectsRepository implements ProjectsRepositoryContract {
  static const _cacheKey = 'projects.list.all';

  Future<ProjectsFetchResult> fetchProjects({
    String search = '',
    String status = '',
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final isFiltered = search.trim().isNotEmpty || status.trim().isNotEmpty;
    try {
      final res = await services.apiClient.get(
        '/projects',
        query: {
          if (search.trim().isNotEmpty) 'search': search.trim(),
          if (status.trim().isNotEmpty) 'status': status.trim(),
          'per_page': 50,
        },
      );
      final list = res.dataList
          .whereType<Map>()
          .map((e) => ProjectModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (!isFiltered) {
        await services.db.writeCache(_cacheKey, res.dataList);
      }
      return ProjectsFetchResult(projects: list);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await readCached(search: search, status: status);
        if (cached != null) return cached;
      }
      rethrow;
    }
  }

  Future<ProjectsFetchResult?> readCached({
    String search = '',
    String status = '',
  }) async {
    if (!AppServices.isInitialized) return null;
    final raw = await AppServices.instance.db.readCacheList(_cacheKey);
    if (raw == null) return null;
    var list = raw
        .whereType<Map>()
        .map((e) => ProjectModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    if (status.trim().isNotEmpty) {
      list = list
          .where((p) => p.status.toLowerCase() == status.trim().toLowerCase())
          .toList();
    }
    if (search.trim().isNotEmpty) {
      final q = search.trim().toLowerCase();
      list = list
          .where(
            (p) =>
                p.name.toLowerCase().contains(q) ||
                p.code.toLowerCase().contains(q) ||
                p.location.toLowerCase().contains(q) ||
                p.clientName.toLowerCase().contains(q),
          )
          .toList();
    }
    return ProjectsFetchResult(projects: list, fromCache: true);
  }

  @override
  Future<domain.ProjectsFetchResult> getProjects({
    String search = '',
    String status = '',
  }) async {
    final result = await fetchProjects(search: search, status: status);
    return domain.ProjectsFetchResult(
      projects: result.projects,
      fromCache: result.fromCache,
    );
  }

  Future<String> fetchNextCode() async {
    if (!AppServices.isInitialized) return '';
    final res = await AppServices.instance.apiClient.get('/projects/next-code');
    return res.dataMap['project_code']?.toString() ?? '';
  }

  @override
  Future<String> getNextProjectCode() => fetchNextCode();

  Future<Map<String, dynamic>> fetchProjectDetail(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final cacheKey = 'projects.detail.$id';
    final services = AppServices.instance;
    try {
      final res = await services.apiClient.get('/projects/$id');
      await services.db.writeCache(cacheKey, res.dataMap);
      return res.dataMap;
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheMap(cacheKey);
        if (cached != null) return cached;
      }
      rethrow;
    }
  }

  @override
  Future<ProjectEntity> createProject(ProjectSubmission submission) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final payload = _buildPayload(submission, includeProjectCode: true);
    try {
      if (await services.connectivity.checkOnline()) {
        final res = await services.apiClient.post('/projects', body: payload);
        final model = ProjectModel.fromJson(res.dataMap);
        await _upsertCached(model);
        return model;
      }
    } on ApiException catch (e) {
      if (!e.isRetryable) rethrow;
    }

    final localId = -DateTime.now().microsecondsSinceEpoch;
    final model = _localModel(localId, submission);
    await services.outbox.submitOrQueue(
      kind: 'project.create',
      entityType: 'project',
      operation: 'create',
      localEntityId: localId.toString(),
      label: 'Tambah proyek ${model.name}',
      method: 'POST',
      path: '/projects',
      payload: payload,
    );
    await _upsertCached(model);
    return model;
  }

  @override
  Future<ProjectEntity> updateProject(
    int id,
    ProjectSubmission submission,
  ) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final payload = _buildPayload(submission, includeProjectCode: false);
    final path = '/projects/$id';
    try {
      if (await services.connectivity.checkOnline()) {
        final res = await services.apiClient.put(path, body: payload);
        final model = ProjectModel.fromJson(res.dataMap);
        await _upsertCached(model);
        return model;
      }
    } on ApiException catch (e) {
      if (!e.isRetryable) rethrow;
    }

    final model = _localModel(id, submission);
    await services.outbox.submitOrQueue(
      kind: 'project.update',
      entityType: 'project',
      operation: 'update',
      serverEntityId: id.toString(),
      label: 'Perbarui proyek ${model.name}',
      method: 'PUT',
      path: path,
      payload: payload,
    );
    await _upsertCached(model);
    return model;
  }

  Map<String, dynamic> _buildPayload(
    ProjectSubmission submission, {
    required bool includeProjectCode,
  }) {
    final newClientName = submission.newClientName?.trim() ?? '';
    final newClientPhone = submission.newClientPhone?.trim() ?? '';
    return <String, dynamic>{
      if (includeProjectCode) 'project_code': submission.projectCode,
      'name': submission.name,
      'location': submission.location,
      'manager': submission.manager,
      'client_id': submission.clientId,
      if (submission.clientId == null && newClientName.isNotEmpty) ...{
        'client_name': newClientName,
        if (newClientPhone.isNotEmpty) 'client_phone': newClientPhone,
      },
      'contract_value': submission.contractValue,
      'budget': submission.budget,
      'start_date': submission.startDate,
      'end_date': submission.endDate,
      'status': submission.status,
    };
  }

  @override
  Future<String> deleteProject(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final path = '/projects/$id';
    try {
      if (await services.connectivity.checkOnline()) {
        final res = await services.apiClient.delete(path);
        await _removeCached(id);
        return res.message;
      }
    } on ApiException catch (e) {
      if (!e.isRetryable) rethrow;
    }
    await services.outbox.submitOrQueue(
      kind: 'project.delete',
      entityType: 'project',
      operation: 'delete',
      serverEntityId: id.toString(),
      label: 'Hapus proyek',
      method: 'DELETE',
      path: path,
    );
    await _removeCached(id);
    return 'Penghapusan tersimpan di perangkat dan akan diproses saat internet tersedia.';
  }

  ProjectModel _localModel(int id, ProjectSubmission submission) {
    return ProjectModel(
      id: id,
      code: submission.projectCode ?? 'LOCAL-$id',
      name: submission.name,
      location: submission.location,
      clientId: submission.clientId,
      clientName: submission.newClientName ?? '-',
      contractValue: submission.contractValue.toDouble(),
      budget: submission.budget.toDouble(),
      progress: 0,
      status: submission.status,
      manager: submission.manager,
      startDate: submission.startDate,
      endDate: submission.endDate,
    );
  }

  Future<void> _upsertCached(ProjectModel model) async {
    final services = AppServices.instance;
    final cached = await services.db.readCacheList(_cacheKey);
    final items = (cached ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((e) => (e['id'] as num?)?.toInt() != model.id)
        .toList();
    items.add({
      'id': model.id,
      'project_code': model.code,
      'name': model.name,
      'location': model.location,
      'client_id': model.clientId,
      'client_name': model.clientName,
      'contract_value': model.contractValue,
      'budget': model.budget,
      'spent': model.spent,
      'remaining_budget': model.remainingBudget,
      'progress': model.progress,
      'status': model.status,
      'status_label': model.statusLabel,
      'manager': model.manager,
      'start_date': model.startDate,
      'end_date': model.endDate,
    });
    await services.db.writeCache(_cacheKey, items);
  }

  Future<void> _removeCached(int id) async {
    final services = AppServices.instance;
    final cached = await services.db.readCacheList(_cacheKey);
    if (cached == null) return;
    await services.db.writeCache(
      _cacheKey,
      cached
          .whereType<Map>()
          .where((e) => (e['id'] as num?)?.toInt() != id)
          .toList(),
    );
  }
}
