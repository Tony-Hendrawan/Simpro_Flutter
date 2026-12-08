import '../repositories/surveys_repository_contract.dart';

class DeleteSurveyUseCase {
  final SurveysRepositoryContract _repository;

  const DeleteSurveyUseCase(this._repository);

  Future<String> call(int id) {
    return _repository.deleteSurvey(id);
  }
}
