import 'package:equatable/equatable.dart';

abstract class ReportsExportEvent extends Equatable {
  const ReportsExportEvent();

  @override
  List<Object?> get props => [];
}

class ReportsMetadataLoadRequested extends ReportsExportEvent {
  const ReportsMetadataLoadRequested();
}

class ReportPreviewLoadRequested extends ReportsExportEvent {
  final String reportType;
  final String projectId;
  final String? dateFrom;
  final String? dateTo;
  final String? statusFilter;
  final String? search;
  final bool includeSummary;
  final bool includeNotes;
  final bool includeDetails;
  final List<String> reportSections;

  const ReportPreviewLoadRequested({
    required this.reportType,
    required this.projectId,
    this.dateFrom,
    this.dateTo,
    this.statusFilter,
    this.search,
    this.includeSummary = true,
    this.includeNotes = true,
    this.includeDetails = true,
    this.reportSections = const [],
  });

  @override
  List<Object?> get props => [
    reportType,
    projectId,
    dateFrom,
    dateTo,
    statusFilter,
    search,
    includeSummary,
    includeNotes,
    includeDetails,
    reportSections,
  ];
}

class ReportExportRequested extends ReportsExportEvent {
  final String reportType;
  final String projectId;
  final String format;
  final String? dateFrom;
  final String? dateTo;
  final String? statusFilter;
  final String? search;
  final bool includeSummary;
  final bool includeNotes;
  final bool includeDetails;
  final List<String> reportSections;

  const ReportExportRequested({
    required this.reportType,
    required this.projectId,
    required this.format,
    this.dateFrom,
    this.dateTo,
    this.statusFilter,
    this.search,
    this.includeSummary = true,
    this.includeNotes = true,
    this.includeDetails = true,
    this.reportSections = const [],
  });

  @override
  List<Object?> get props => [
    reportType,
    projectId,
    format,
    dateFrom,
    dateTo,
    statusFilter,
    search,
    includeSummary,
    includeNotes,
    includeDetails,
    reportSections,
  ];
}
