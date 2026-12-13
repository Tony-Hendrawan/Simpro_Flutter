import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/entities/report_export_result.dart';
import '../../domain/entities/report_preview_entity.dart';
import '../../domain/entities/report_project_entity.dart';
import '../../domain/entities/reports_metadata_entity.dart';
import '../../domain/repositories/reports_repository_contract.dart';

class ReportsRepository implements ReportsRepositoryContract {
  static const _cacheKey = 'reports_export_meta_v2';
  static const _previewCachePrefix = 'reports_preview_v1_';

  @override
  Future<ReportsMetadataEntity?> readCachedMetadata() async {
    if (!AppServices.isInitialized) return null;
    final cached = await AppServices.instance.db.readCacheMap(_cacheKey);
    if (cached == null) return null;
    return _parseMetadata(cached, fromCache: true);
  }

  @override
  Future<ReportsMetadataEntity> fetchMetadata() async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }

    final response = await AppServices.instance.apiClient.get('/reports');
    await AppServices.instance.db.writeCache(_cacheKey, response.dataMap);
    return _parseMetadata(response.dataMap, fromCache: false);
  }

  @override
  Future<ReportPreviewEntity?> readCachedPreview(String reportType) async {
    if (!AppServices.isInitialized) return null;
    final cached = await AppServices.instance.db.readCacheMap(
      '$_previewCachePrefix$reportType',
    );
    if (cached == null) return null;
    return _parsePreview(cached, fromCache: true);
  }

  @override
  Future<ReportPreviewEntity> fetchPreview({
    required String reportType,
    required String projectId,
    String? dateFrom,
    String? dateTo,
    String? statusFilter,
    String? search,
    bool includeSummary = true,
    bool includeNotes = true,
    bool includeDetails = true,
    List<String> reportSections = const [],
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }

    final query = <String, dynamic>{
      'report_type': reportType,
      'project_id': projectId,
      if (dateFrom != null && dateFrom.isNotEmpty) 'date_from': dateFrom,
      if (dateTo != null && dateTo.isNotEmpty) 'date_to': dateTo,
      if (statusFilter != null && statusFilter.isNotEmpty)
        'status_filter': statusFilter,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      'include_summary': includeSummary ? '1' : '0',
      'include_notes': includeNotes ? '1' : '0',
      'include_details': includeDetails ? '1' : '0',
      if (reportSections.isNotEmpty) 'report_sections[]': reportSections,
    };

    final response = await AppServices.instance.apiClient.get(
      '/reports/preview',
      query: query,
    );
    await AppServices.instance.db.writeCache(
      '$_previewCachePrefix$reportType',
      response.dataMap,
    );
    return _parsePreview(response.dataMap, fromCache: false);
  }

  ReportsMetadataEntity _parseMetadata(
    Map<String, dynamic> data, {
    required bool fromCache,
  }) {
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

    final availableReports = (data['available_reports'] as List? ?? const [])
        .whereType<Map>()
        .map((raw) {
          final item = Map<String, dynamic>.from(raw);
          final rawOpts = item['filter_options'];
          final opts = <String, String>{};
          if (rawOpts is Map) {
            rawOpts.forEach((k, v) {
              opts['$k'] = '${v ?? ''}';
            });
          }
          return ReportDefinitionEntity(
            type: item['type']?.toString() ?? '',
            title: item['title']?.toString() ?? '',
            description: item['description']?.toString() ?? '',
            filterOptions: opts,
          );
        })
        .where((def) => def.type.isNotEmpty)
        .toList();

    final recentExports = (data['recent_exports'] as List? ?? const [])
        .whereType<Map>()
        .map((raw) {
          final item = Map<String, dynamic>.from(raw);
          return RecentReportExportEntity(
            id: int.tryParse('${item['id'] ?? 0}') ?? 0,
            user: item['user']?.toString() ?? '-',
            action: item['action']?.toString() ?? '',
            target: item['target']?.toString() ?? '',
            createdAt: DateTime.tryParse(item['created_at']?.toString() ?? ''),
          );
        })
        .toList();

    return ReportsMetadataEntity(
      availableTypes: types,
      projects: projects,
      availableReports: availableReports,
      recentExports: recentExports,
      canExport: data['can_export'] != false,
      canViewRecentExports: data['can_view_recent_exports'] == true,
      fromCache: fromCache,
    );
  }

  ReportPreviewEntity _parsePreview(
    Map<String, dynamic> data, {
    required bool fromCache,
  }) {
    final headers = (data['headers'] as List? ?? const [])
        .map((e) => '$e')
        .toList();
    final rows = (data['rows'] as List? ?? const [])
        .whereType<List>()
        .map((r) => List<dynamic>.from(r))
        .toList();
    final summary = (data['summary'] as List? ?? const []).whereType<Map>().map(
      (raw) {
        final m = Map<String, dynamic>.from(raw);
        return ReportSummaryMetric(
          label: m['label']?.toString() ?? '',
          value: m['value']?.toString() ?? '0',
          tone: m['tone']?.toString() ?? 'slate',
        );
      },
    ).toList();

    return ReportPreviewEntity(
      reportType: data['report_type']?.toString() ?? '',
      projectLabel: data['project_label']?.toString() ?? 'Semua Proyek',
      periodLabel: data['period_label']?.toString() ?? 'Semua Periode',
      headers: headers,
      rows: rows,
      totalCount: int.tryParse('${data['total_count'] ?? rows.length}') ?? 0,
      summary: summary,
      fromCache: fromCache,
    );
  }

  @override
  Future<ReportExportResult> export({
    required String reportType,
    required String projectId,
    required String format,
    String? dateFrom,
    String? dateTo,
    String? statusFilter,
    String? search,
    bool includeSummary = true,
    bool includeNotes = true,
    bool includeDetails = true,
    List<String> reportSections = const [],
    void Function(int percent, String stage)? onProgress,
  }) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }

    onProgress?.call(12, 'Menyiapkan filter & data laporan...');
    final body = <String, dynamic>{
      'report_type': reportType,
      'project_id': projectId,
      'format': format,
      if (dateFrom != null && dateFrom.isNotEmpty) 'date_from': dateFrom,
      if (dateTo != null && dateTo.isNotEmpty) 'date_to': dateTo,
      if (statusFilter != null && statusFilter.isNotEmpty)
        'status_filter': statusFilter,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      'include_summary': includeSummary,
      'include_notes': includeNotes,
      'include_details': includeDetails,
      if (reportSections.isNotEmpty) 'report_sections[]': reportSections,
    };

    if (format == 'json') {
      onProgress?.call(55, 'Mengambil pratinjau data...');
      final response = await AppServices.instance.apiClient.post(
        '/reports/export',
        body: body,
      );
      onProgress?.call(100, 'Data laporan siap.');
      return ReportExportResult(
        reportType: reportType,
        format: format,
        preview: response.dataMap,
      );
    }

    onProgress?.call(
      45,
      format == 'excel'
          ? 'Menyusun berkas Excel / CSV...'
          : 'Memproses dokumen PDF...',
    );
    final response = await AppServices.instance.apiClient.postBytes(
      '/reports/export',
      body: body,
    );
    onProgress?.call(90, 'Mengunduh berkas ke perangkat...');
    onProgress?.call(100, 'Berkas laporan berhasil dibuat!');

    return ReportExportResult(
      reportType: reportType,
      format: format,
      bytes: response.bodyBytes,
    );
  }
}
