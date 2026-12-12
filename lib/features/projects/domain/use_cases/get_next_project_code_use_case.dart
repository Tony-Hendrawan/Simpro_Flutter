import '../repositories/projects_repository_contract.dart';

class GetNextProjectCodeUseCase {
  final ProjectsRepositoryContract _repository;

  const GetNextProjectCodeUseCase(this._repository);

  Future<String> call() {
    return _repository.getNextProjectCode();
  }
}
