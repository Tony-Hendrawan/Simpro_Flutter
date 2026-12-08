import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/entities/report_export_result.dart';
import '../../domain/entities/report_project_entity.dart';
import '../../domain/entities/reports_metadata_entity.dart';
import '../../domain/repositories/reports_repository_contract.dart';

class ReportsRepository implements ReportsRepositoryContract {
  static const _cacheKey = 'reports_export_meta_v1';

  @override
  Future<ReportsMetadataEntity?> readCachedMetadata() async {
    if (!AppServices.isInitialized) return null;
    final cached = await AppServices.instance.db.readCacheMap(_cacheKey);
    if (cached == null) return null;
    return _parseMetadata(cached);
  }

  @override
  Future<ReportsMetadataEntity> fetchMetadata() async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }

    final response = await AppServices.instance.apiClient.get('/reports');
    await AppServices.instance.db.writeCache(_cacheKey, response.dataMap);
    return _parseMetadata(response.dataMap);
  }

  ReportsMetadataEntity _parseMetadata(Map<String, dynamic> data) {
    final types = (data['available_report_types'] as List? ?? const [])
        .map((value) => '$value')
        .where((value) => value.isNotEmpty)
        .toList();
    final projects = (data['projects'] as List? ?? const [])
        .whereType<Map>()
        .map((raw) {
          final item = Map<String, dynamic>.from(raw);
          return ReportProjectEntity(
            id: '${item['id']}',
            projectCode: item['project_code']?.toString(),
            name: item['name']?.toString() ?? '',
          );
        })
        .toList();
    return ReportsMetadataEntity(availableTypes: types, projects: projects);
  }

  @override
  Future<ReportExportResult> export({
    required String reportType,
    required String projectId,
    required String format,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }

    final body = {
      'report_type': reportType,
      'project_id': projectId,
      'format': format,
    };
    if (format == 'json') {
      final response = await AppServices.instance.apiClient.post(
        '/reports/export',
        body: body,
      );
      return ReportExportResult(
        reportType: reportType,
        format: format,
        preview: response.dataMap,
      );
    }

    final response = await AppServices.instance.apiClient.postBytes(
      '/reports/export',
      body: body,
    );
    return ReportExportResult(
      reportType: reportType,
      format: format,
      bytes: response.bodyBytes,
    );
  }
}
