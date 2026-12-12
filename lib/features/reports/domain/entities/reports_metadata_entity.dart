import 'package:equatable/equatable.dart';

import 'report_preview_entity.dart';
import 'report_project_entity.dart';

class ReportsMetadataEntity extends Equatable {
  final List<String> availableTypes;
  final List<ReportProjectEntity> projects;
  final List<ReportDefinitionEntity> availableReports;
  final List<RecentReportExportEntity> recentExports;
  final bool canExport;
  final bool canViewRecentExports;
  final bool fromCache;

  const ReportsMetadataEntity({
    required this.availableTypes,
    required this.projects,
    this.availableReports = const [],
    this.recentExports = const [],
    this.canExport = true,
    this.canViewRecentExports = false,
    this.fromCache = false,
  });

  @override
  List<Object?> get props => [
    availableTypes,
    projects,
    availableReports,
    recentExports,
    canExport,
    canViewRecentExports,
    fromCache,
  ];
}
