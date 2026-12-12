import 'package:equatable/equatable.dart';

class ReportDefinitionEntity extends Equatable {
  final String type;
  final String title;
  final String description;
  final Map<String, String> filterOptions;

  const ReportDefinitionEntity({
    required this.type,
    required this.title,
    this.description = '',
    this.filterOptions = const {},
  });

  @override
  List<Object?> get props => [type, title, description, filterOptions];
}

class ReportSummaryMetric extends Equatable {
  final String label;
  final String value;
  final String tone;

  const ReportSummaryMetric({
    required this.label,
    required this.value,
    this.tone = 'slate',
  });

  @override
  List<Object?> get props => [label, value, tone];
}

class ReportPreviewEntity extends Equatable {
  final String reportType;
  final String projectLabel;
  final String periodLabel;
  final List<String> headers;
  final List<List<dynamic>> rows;
  final int totalCount;
  final List<ReportSummaryMetric> summary;
  final bool fromCache;

  const ReportPreviewEntity({
    required this.reportType,
    required this.projectLabel,
    required this.periodLabel,
    required this.headers,
    required this.rows,
    required this.totalCount,
    this.summary = const [],
    this.fromCache = false,
  });

  @override
  List<Object?> get props => [
    reportType,
    projectLabel,
    periodLabel,
    headers,
    rows,
    totalCount,
    summary,
    fromCache,
  ];
}

class RecentReportExportEntity extends Equatable {
  final int id;
  final String user;
  final String action;
  final String target;
  final DateTime? createdAt;

  const RecentReportExportEntity({
    required this.id,
    required this.user,
    required this.action,
    required this.target,
    this.createdAt,
  });

  @override
  List<Object?> get props => [id, user, action, target, createdAt];
}
