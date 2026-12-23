import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/features/reports/domain/entities/report_export_result.dart';
import 'package:simpro/features/reports/domain/entities/report_preview_entity.dart';
import 'package:simpro/features/reports/domain/entities/reports_metadata_entity.dart';
import 'package:simpro/features/reports/domain/repositories/reports_repository_contract.dart';
import 'package:simpro/features/reports/domain/use_cases/export_report_use_case.dart';
import 'package:simpro/features/reports/domain/use_cases/get_reports_metadata_use_case.dart';
import 'package:simpro/features/reports/presentation/blocs/reports_export_bloc.dart';
import 'package:simpro/features/reports/presentation/blocs/reports_export_event.dart';

class _ReportsRepositoryFake implements ReportsRepositoryContract {
  String? requestedType;
  String? requestedProjectId;
  String? requestedFormat;
  String? requestedStatusFilter;

  @override
  Future<ReportsMetadataEntity?> readCachedMetadata() async => null;

  @override
  Future<ReportsMetadataEntity> fetchMetadata() async =>
      const ReportsMetadataEntity(availableTypes: [], projects: []);

  @override
  Future<ReportPreviewEntity?> readCachedPreview(String reportType) async =>
      null;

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
    return ReportPreviewEntity(
      reportType: reportType,
      projectLabel: 'Semua Proyek',
      periodLabel: 'Semua Periode',
      headers: const ['Kode', 'Nama'],
      rows: const [
        ['PRJ-01', 'Proyek Demo'],
      ],
      totalCount: 1,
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
    requestedType = reportType;
    requestedProjectId = projectId;
    requestedFormat = format;
    requestedStatusFilter = statusFilter;
    onProgress?.call(100, 'Selesai');
    return ReportExportResult(
      reportType: reportType,
      format: format,
      preview: const {'report_type': 'material'},
    );
  }
}

void main() {
  test('exports report using the selected type, project, and format', () async {
    final repository = _ReportsRepositoryFake();
    final bloc = ReportsExportBloc(
      getMetadataUseCase: GetReportsMetadataUseCase(repository),
      exportReportUseCase: ExportReportUseCase(repository),
      repository: repository,
    );
    addTearDown(bloc.close);

    final completed = bloc.stream.firstWhere(
      (state) => !state.exporting && state.exportResult != null,
    );
    bloc.add(
      const ReportExportRequested(
        reportType: 'material',
        projectId: '12',
        format: 'json',
        statusFilter: 'approved',
      ),
    );
    final state = await completed;

    expect(repository.requestedType, 'material');
    expect(repository.requestedProjectId, '12');
    expect(repository.requestedFormat, 'json');
    expect(repository.requestedStatusFilter, 'approved');
    expect(state.exportProgress, 100);
    expect(state.exportResult?.preview, {'report_type': 'material'});
  });
}
