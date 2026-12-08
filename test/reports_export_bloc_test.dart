import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/features/reports/domain/entities/report_export_result.dart';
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

  @override
  Future<ReportsMetadataEntity?> readCachedMetadata() async => null;

  @override
  Future<ReportsMetadataEntity> fetchMetadata() async =>
      const ReportsMetadataEntity(availableTypes: [], projects: []);

  @override
  Future<ReportExportResult> export({
    required String reportType,
    required String projectId,
    required String format,
  }) async {
    requestedType = reportType;
    requestedProjectId = projectId;
    requestedFormat = format;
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
      ),
    );
    final state = await completed;

    expect(repository.requestedType, 'material');
    expect(repository.requestedProjectId, '12');
    expect(repository.requestedFormat, 'json');
    expect(state.exportResult?.preview, {'report_type': 'material'});
  });
}
