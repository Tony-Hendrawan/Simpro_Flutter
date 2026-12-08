import 'package:equatable/equatable.dart';

abstract class ReportsExportEvent extends Equatable {
  const ReportsExportEvent();

  @override
  List<Object?> get props => [];
}

class ReportsMetadataLoadRequested extends ReportsExportEvent {
  const ReportsMetadataLoadRequested();
}

class ReportExportRequested extends ReportsExportEvent {
  final String reportType;
  final String projectId;
  final String format;

  const ReportExportRequested({
    required this.reportType,
    required this.projectId,
    required this.format,
  });

  @override
  List<Object?> get props => [reportType, projectId, format];
}
