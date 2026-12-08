import '../entities/survey_mutation_result.dart';
import '../repositories/surveys_repository_contract.dart';

class SubmitSurveyDraftUseCase {
  final SurveysRepositoryContract _repository;

  const SubmitSurveyDraftUseCase(this._repository);

  Future<SurveyMutationResult> call(int id, {required String label}) {
    return _repository.submitDraft(id, label: label);
  }
}
