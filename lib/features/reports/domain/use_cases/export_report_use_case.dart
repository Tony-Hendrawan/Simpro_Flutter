import '../entities/report_export_result.dart';
import '../repositories/reports_repository_contract.dart';

class ExportReportUseCase {
  final ReportsRepositoryContract _repository;

  const ExportReportUseCase(this._repository);

  Future<ReportExportResult> call({
    required String reportType,
    required String projectId,
    required String format,
  }) {
    return _repository.export(
      reportType: reportType,
      projectId: projectId,
      format: format,
    );
  }
}
