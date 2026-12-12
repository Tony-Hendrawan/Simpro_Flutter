import '../entities/project_entity.dart';
import '../entities/project_submission.dart';
import '../repositories/projects_repository_contract.dart';

class UpdateProjectUseCase {
  final ProjectsRepositoryContract _repository;

  const UpdateProjectUseCase(this._repository);

  Future<ProjectEntity> call(int id, ProjectSubmission submission) {
    return _repository.updateProject(id, submission);
  }
}
