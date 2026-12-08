import '../entities/projects_fetch_result.dart';
import '../repositories/projects_repository_contract.dart';

class GetProjectsUseCase {
  final ProjectsRepositoryContract _repository;

  const GetProjectsUseCase(this._repository);

  Future<ProjectsFetchResult> call({String search = '', String status = ''}) {
    return _repository.getProjects(search: search, status: status);
  }
}
