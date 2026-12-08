import '../entities/project_entity.dart';
import '../entities/project_submission.dart';
import '../repositories/projects_repository_contract.dart';

class CreateProjectUseCase {
  final ProjectsRepositoryContract _repository;

  const CreateProjectUseCase(this._repository);

  Future<ProjectEntity> call(ProjectSubmission submission) {
    return _repository.createProject(submission);
  }
}
