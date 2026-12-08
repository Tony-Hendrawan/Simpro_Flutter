import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/entities/reports_metadata_entity.dart';
import '../../domain/use_cases/export_report_use_case.dart';
import '../../domain/use_cases/get_reports_metadata_use_case.dart';
import 'reports_export_event.dart';
import 'reports_export_state.dart';

class ReportsExportBloc extends Bloc<ReportsExportEvent, ReportsExportState> {
  final GetReportsMetadataUseCase getMetadataUseCase;
  final ExportReportUseCase exportReportUseCase;
  int _feedbackId = 0;

  ReportsExportBloc({
    required this.getMetadataUseCase,
    required this.exportReportUseCase,
  }) : super(const ReportsExportState()) {
    on<ReportsMetadataLoadRequested>(_onLoadMetadata);
    on<ReportExportRequested>(_onExport);
  }

  Future<void> _onLoadMetadata(
    ReportsMetadataLoadRequested event,
    Emitter<ReportsExportState> emit,
  ) async {
    emit(
      state.copyWith(
        loadingMetadata: true,
        clearMetadataError: true,
        feedback: null,
      ),
    );

    ReportsMetadataEntity? cached;
    try {
      cached = await getMetadataUseCase.readCached();
    } catch (error) {
      emit(
        state.copyWith(loadingMetadata: false, metadataError: error.toString()),
      );
      return;
    }
    if (cached != null) {
      emit(state.copyWith(metadata: cached, loadingMetadata: false));
    }

    try {
      final metadata = await getMetadataUseCase();
      emit(
        state.copyWith(
          metadata: metadata,
          loadingMetadata: false,
          clearMetadataError: true,
        ),
      );
    } catch (error) {
      final message = cached != null
          ? null
          : error is ApiException &&
                error.message == 'Layanan aplikasi belum siap.'
          ? error.message
          : 'Mode offline: belum ada riwayat laporan tersimpan.';
      emit(state.copyWith(loadingMetadata: false, metadataError: message));
    }
  }

  Future<void> _onExport(
    ReportExportRequested event,
    Emitter<ReportsExportState> emit,
  ) async {
    emit(
      state.copyWith(exporting: true, clearExportResult: true, feedback: null),
    );
    try {
      final result = await exportReportUseCase(
        reportType: event.reportType,
        projectId: event.projectId,
        format: event.format,
      );
      emit(state.copyWith(exporting: false, exportResult: result));
    } catch (error) {
      emit(
        state.copyWith(
          exporting: false,
          feedback: error.toString(),
          feedbackSuccess: false,
          feedbackId: ++_feedbackId,
        ),
      );
    }
  }
}
