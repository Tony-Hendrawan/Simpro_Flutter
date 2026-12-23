import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_exception.dart';
import '../../domain/entities/report_preview_entity.dart';
import '../../domain/entities/reports_metadata_entity.dart';
import '../../domain/repositories/reports_repository_contract.dart';
import '../../domain/use_cases/export_report_use_case.dart';
import '../../domain/use_cases/get_reports_metadata_use_case.dart';
import 'reports_export_event.dart';
import 'reports_export_state.dart';

class ReportsExportBloc extends Bloc<ReportsExportEvent, ReportsExportState> {
  final GetReportsMetadataUseCase getMetadataUseCase;
  final ExportReportUseCase exportReportUseCase;
  final ReportsRepositoryContract? repository;
  int _feedbackId = 0;

  ReportsExportBloc({
    required this.getMetadataUseCase,
    required this.exportReportUseCase,
    this.repository,
  }) : super(const ReportsExportState()) {
    on<ReportsMetadataLoadRequested>(_onLoadMetadata);
    on<ReportPreviewLoadRequested>(_onLoadPreview);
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
      emit(
        state.copyWith(
          metadata: cached,
          loadingMetadata: false,
          isOffline: true,
        ),
      );
    }

    try {
      final metadata = await getMetadataUseCase();
      emit(
        state.copyWith(
          metadata: metadata,
          loadingMetadata: false,
          isOffline: false,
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
      emit(
        state.copyWith(
          loadingMetadata: false,
          isOffline: true,
          metadataError: message,
        ),
      );
    }
  }

  Future<void> _onLoadPreview(
    ReportPreviewLoadRequested event,
    Emitter<ReportsExportState> emit,
  ) async {
    final repo = repository;
    if (repo == null) return;

    emit(
      state.copyWith(
        loadingPreview: true,
        clearPreviewError: true,
        feedback: null,
      ),
    );

    ReportPreviewEntity? cachedPreview;
    try {
      cachedPreview = await repo.readCachedPreview(event.reportType);
      if (cachedPreview != null && state.preview == null) {
        emit(state.copyWith(preview: cachedPreview));
      }
    } catch (_) {}

    try {
      final preview = await repo.fetchPreview(
        reportType: event.reportType,
        projectId: event.projectId,
        dateFrom: event.dateFrom,
        dateTo: event.dateTo,
        statusFilter: event.statusFilter,
        search: event.search,
        includeSummary: event.includeSummary,
        includeNotes: event.includeNotes,
        includeDetails: event.includeDetails,
        reportSections: event.reportSections,
      );
      emit(
        state.copyWith(
          preview: preview,
          loadingPreview: false,
          isOffline: false,
          clearPreviewError: true,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          loadingPreview: false,
          isOffline: true,
          preview: cachedPreview ?? state.preview,
          previewError: cachedPreview != null
              ? null
              : 'Mode offline: pratinjau laporan tidak dapat dimuat.',
        ),
      );
    }
  }

  Future<void> _onExport(
    ReportExportRequested event,
    Emitter<ReportsExportState> emit,
  ) async {
    emit(
      state.copyWith(
        exporting: true,
        exportProgress: 5,
        exportStage: 'Menyiapkan data laporan...',
        exportStatus: ReportExportStatus.processing,
        clearExportResult: true,
        feedback: null,
      ),
    );
    try {
      final result = await exportReportUseCase(
        reportType: event.reportType,
        projectId: event.projectId,
        format: event.format,
        dateFrom: event.dateFrom,
        dateTo: event.dateTo,
        statusFilter: event.statusFilter,
        search: event.search,
        includeSummary: event.includeSummary,
        includeNotes: event.includeNotes,
        includeDetails: event.includeDetails,
        reportSections: event.reportSections,
        onProgress: (pct, stage) {
          if (!isClosed) {
            emit(
              state.copyWith(
                exporting: true,
                exportProgress: pct.clamp(1, 100),
                exportStage: stage,
              ),
            );
          }
        },
      );
      emit(
        state.copyWith(
          exporting: false,
          exportProgress: 100,
          exportStage: 'Laporan selesai dibuat!',
          exportStatus: ReportExportStatus.success,
          exportResult: result,
        ),
      );
    } catch (error) {
      final waiting = error is ApiException && error.isRetryable;
      emit(
        state.copyWith(
          exporting: false,
          exportProgress: 0,
          exportStage: waiting
              ? 'Menunggu koneksi untuk memproses laporan...'
              : '',
          exportStatus: waiting
              ? ReportExportStatus.waitingConnection
              : ReportExportStatus.failed,
          feedback: error.toString(),
          feedbackSuccess: false,
          feedbackId: ++_feedbackId,
        ),
      );
    }
  }
}
