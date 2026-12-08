import '../entities/report_export_result.dart';
import '../entities/reports_metadata_entity.dart';

abstract interface class ReportsRepositoryContract {
  Future<ReportsMetadataEntity?> readCachedMetadata();

  Future<ReportsMetadataEntity> fetchMetadata();

  Future<ReportExportResult> export({
    required String reportType,
    required String projectId,
    required String format,
  });
}
