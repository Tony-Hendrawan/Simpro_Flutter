import 'package:equatable/equatable.dart';

import '../../domain/entities/report_export_result.dart';
import '../../domain/entities/report_preview_entity.dart';
import '../../domain/entities/reports_metadata_entity.dart';

enum ReportExportStatus { idle, waitingConnection, processing, success, failed }

class ReportsExportState extends Equatable {
  final ReportsMetadataEntity? metadata;
  final ReportPreviewEntity? preview;
  final ReportExportResult? exportResult;
  final bool loadingMetadata;
  final bool loadingPreview;
  final bool exporting;
  final int exportProgress;
  final String exportStage;
  final bool isOffline;
  final String? metadataError;
  final String? previewError;
  final String? feedback;
  final bool feedbackSuccess;
  final int feedbackId;
  final ReportExportStatus exportStatus;

  const ReportsExportState({
    this.metadata,
    this.preview,
    this.exportResult,
    this.loadingMetadata = true,
    this.loadingPreview = false,
    this.exporting = false,
    this.exportProgress = 0,
    this.exportStage = '',
    this.isOffline = false,
    this.metadataError,
    this.previewError,
    this.feedback,
    this.feedbackSuccess = false,
    this.feedbackId = 0,
    this.exportStatus = ReportExportStatus.idle,
  });

  ReportsExportState copyWith({
    ReportsMetadataEntity? metadata,
    ReportPreviewEntity? preview,
    bool clearPreview = false,
    ReportExportResult? exportResult,
    bool clearExportResult = false,
    bool? loadingMetadata,
    bool? loadingPreview,
    bool? exporting,
    int? exportProgress,
    String? exportStage,
    bool? isOffline,
    String? metadataError,
    bool clearMetadataError = false,
    String? previewError,
    bool clearPreviewError = false,
    String? feedback,
    bool? feedbackSuccess,
    int? feedbackId,
    ReportExportStatus? exportStatus,
  }) {
    return ReportsExportState(
      metadata: metadata ?? this.metadata,
      preview: clearPreview ? null : preview ?? this.preview,
      exportResult: clearExportResult
          ? null
          : exportResult ?? this.exportResult,
      loadingMetadata: loadingMetadata ?? this.loadingMetadata,
      loadingPreview: loadingPreview ?? this.loadingPreview,
      exporting: exporting ?? this.exporting,
      exportProgress: exportProgress ?? this.exportProgress,
      exportStage: exportStage ?? this.exportStage,
      isOffline: isOffline ?? this.isOffline,
      metadataError: clearMetadataError
          ? null
          : metadataError ?? this.metadataError,
      previewError: clearPreviewError
          ? null
          : previewError ?? this.previewError,
      feedback: feedback,
      feedbackSuccess: feedbackSuccess ?? this.feedbackSuccess,
      feedbackId: feedbackId ?? this.feedbackId,
      exportStatus: exportStatus ?? this.exportStatus,
    );
  }

  @override
  List<Object?> get props => [
    metadata,
    preview,
    exportResult,
    loadingMetadata,
    loadingPreview,
    exporting,
    exportProgress,
    exportStage,
    isOffline,
    metadataError,
    previewError,
    feedback,
    feedbackSuccess,
    feedbackId,
    exportStatus,
  ];
}
