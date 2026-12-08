import '../repositories/projects_repository_contract.dart';

class DeleteProjectUseCase {
  final ProjectsRepositoryContract _repository;

  const DeleteProjectUseCase(this._repository);

  Future<String> call(int id) {
    return _repository.deleteProject(id);
  }
}
