import '../entities/survey_entity.dart';
import '../repositories/surveys_repository_contract.dart';

class FetchSurveyDetailUseCase {
  final SurveysRepositoryContract _repository;

  const FetchSurveyDetailUseCase(this._repository);

  Future<SurveyEntity> call(int id) {
    return _repository.fetchSurveyDetail(id);
  }
}
