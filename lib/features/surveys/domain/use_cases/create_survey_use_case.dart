import '../entities/survey_mutation_result.dart';
import '../entities/survey_submission.dart';
import '../repositories/surveys_repository_contract.dart';

class CreateSurveyUseCase {
  final SurveysRepositoryContract _repository;

  const CreateSurveyUseCase(this._repository);

  Future<SurveyMutationResult> call(SurveySubmission submission) {
    return _repository.createSurvey(submission);
  }
}
