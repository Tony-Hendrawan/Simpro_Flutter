import '../entities/report_export_result.dart';
import '../repositories/reports_repository_contract.dart';

class ExportReportUseCase {
  final ReportsRepositoryContract _repository;

  const ExportReportUseCase(this._repository);

  Future<ReportExportResult> call({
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
  }) {
    return _repository.export(
      reportType: reportType,
      projectId: projectId,
      format: format,
      dateFrom: dateFrom,
      dateTo: dateTo,
      statusFilter: statusFilter,
      search: search,
      includeSummary: includeSummary,
      includeNotes: includeNotes,
      includeDetails: includeDetails,
      reportSections: reportSections,
      onProgress: onProgress,
    );
  }
}
