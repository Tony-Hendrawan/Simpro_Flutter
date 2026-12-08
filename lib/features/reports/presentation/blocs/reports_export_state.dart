import 'package:equatable/equatable.dart';

import '../../domain/entities/report_export_result.dart';
import '../../domain/entities/reports_metadata_entity.dart';

class ReportsExportState extends Equatable {
  final ReportsMetadataEntity? metadata;
  final ReportExportResult? exportResult;
  final bool loadingMetadata;
  final bool exporting;
  final String? metadataError;
  final String? feedback;
  final bool feedbackSuccess;
  final int feedbackId;

  const ReportsExportState({
    this.metadata,
    this.exportResult,
    this.loadingMetadata = true,
    this.exporting = false,
    this.metadataError,
    this.feedback,
    this.feedbackSuccess = false,
    this.feedbackId = 0,
  });

  ReportsExportState copyWith({
    ReportsMetadataEntity? metadata,
    ReportExportResult? exportResult,
    bool clearExportResult = false,
    bool? loadingMetadata,
    bool? exporting,
    String? metadataError,
    bool clearMetadataError = false,
    String? feedback,
    bool? feedbackSuccess,
    int? feedbackId,
  }) {
    return ReportsExportState(
      metadata: metadata ?? this.metadata,
      exportResult: clearExportResult
          ? null
          : exportResult ?? this.exportResult,
      loadingMetadata: loadingMetadata ?? this.loadingMetadata,
      exporting: exporting ?? this.exporting,
      metadataError: clearMetadataError
          ? null
          : metadataError ?? this.metadataError,
      feedback: feedback,
      feedbackSuccess: feedbackSuccess ?? this.feedbackSuccess,
      feedbackId: feedbackId ?? this.feedbackId,
    );
  }

  @override
  List<Object?> get props => [
    metadata,
    exportResult,
    loadingMetadata,
    exporting,
    metadataError,
    feedback,
    feedbackSuccess,
    feedbackId,
  ];
}
