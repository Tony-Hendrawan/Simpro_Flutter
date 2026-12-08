import 'project_entity.dart';

class ProjectsFetchResult {
  final List<ProjectEntity> projects;
  final bool fromCache;

  const ProjectsFetchResult({required this.projects, this.fromCache = false});
}
