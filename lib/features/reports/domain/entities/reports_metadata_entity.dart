import 'package:equatable/equatable.dart';

import 'report_project_entity.dart';

class ReportsMetadataEntity extends Equatable {
  final List<String> availableTypes;
  final List<ReportProjectEntity> projects;

  const ReportsMetadataEntity({
    required this.availableTypes,
    required this.projects,
  });

  @override
  List<Object?> get props => [availableTypes, projects];
}
