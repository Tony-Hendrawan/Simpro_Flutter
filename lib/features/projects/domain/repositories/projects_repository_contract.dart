import '../entities/projects_fetch_result.dart';
import '../entities/project_entity.dart';
import '../entities/project_submission.dart';

abstract interface class ProjectsRepositoryContract {
  Future<ProjectsFetchResult> getProjects({
    String search = '',
    String status = '',
  });

  Future<String> getNextProjectCode();

  Future<ProjectEntity> createProject(ProjectSubmission submission);

  Future<ProjectEntity> updateProject(int id, ProjectSubmission submission);

  Future<String> deleteProject(int id);
}
