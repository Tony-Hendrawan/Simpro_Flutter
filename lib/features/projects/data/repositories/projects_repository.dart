import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../models/project_model.dart';

class ProjectsFetchResult {
  final List<ProjectModel> projects;
  final bool fromCache;

  const ProjectsFetchResult({required this.projects, this.fromCache = false});
}

class ProjectsRepository {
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
        await services.db.writeCache(
          _cacheKey,
          res.dataList,
        );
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

  Future<String> fetchNextCode() async {
    if (!AppServices.isInitialized) return '';
    final res = await AppServices.instance.apiClient.get('/projects/next-code');
    return res.dataMap['project_code']?.toString() ?? '';
  }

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

  Future<ProjectModel> createProject(Map<String, dynamic> payload) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res = await AppServices.instance.apiClient.post(
      '/projects',
      body: payload,
    );
    return ProjectModel.fromJson(res.dataMap);
  }

  Future<ProjectModel> updateProject(int id, Map<String, dynamic> payload) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res = await AppServices.instance.apiClient.put(
      '/projects/$id',
      body: payload,
    );
    return ProjectModel.fromJson(res.dataMap);
  }

  Future<String> deleteProject(int id) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final res = await AppServices.instance.apiClient.delete('/projects/$id');
    return res.message;
  }
}
