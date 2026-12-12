import 'package:equatable/equatable.dart';

import '../../domain/entities/project_entity.dart';

class ProjectsState extends Equatable {
  final List<ProjectEntity> projects;
  final bool loading;
  final bool fromCache;
  final String? error;

  const ProjectsState({
    this.projects = const [],
    this.loading = true,
    this.fromCache = false,
    this.error,
  });

  @override
  List<Object?> get props => [projects, loading, fromCache, error];
}
