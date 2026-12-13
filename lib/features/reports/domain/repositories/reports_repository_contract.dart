import '../entities/report_export_result.dart';
import '../entities/report_preview_entity.dart';
import '../entities/reports_metadata_entity.dart';

abstract interface class ReportsRepositoryContract {
  Future<ReportsMetadataEntity?> readCachedMetadata();

  Future<ReportsMetadataEntity> fetchMetadata();

  Future<ReportPreviewEntity?> readCachedPreview(String reportType);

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
  });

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
  });
}
