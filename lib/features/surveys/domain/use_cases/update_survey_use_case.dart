import '../entities/survey_mutation_result.dart';
import '../entities/survey_submission.dart';
import '../repositories/surveys_repository_contract.dart';

class UpdateSurveyUseCase {
  final SurveysRepositoryContract _repository;

  const UpdateSurveyUseCase(this._repository);

  Future<SurveyMutationResult> call(int id, SurveySubmission submission) {
    return _repository.updateSurvey(id, submission);
  }
}
