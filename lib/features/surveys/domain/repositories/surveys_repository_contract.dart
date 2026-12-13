import '../entities/survey_entity.dart';
import '../entities/survey_mutation_result.dart';
import '../entities/survey_submission.dart';
import '../entities/surveys_fetch_result.dart';

abstract interface class SurveysRepositoryContract {
  Future<SurveysFetchResult> fetchSurveys({
    String status = '',
    String search = '',
    bool approvalsMode = false,
  });

  Future<SurveyEntity> fetchSurveyDetail(int id);

  Future<SurveyMutationResult> createSurvey(SurveySubmission submission);

  Future<SurveyMutationResult> updateSurvey(
    int id,
    SurveySubmission submission,
  );

  Future<SurveyMutationResult> submitDraft(int id, {required String label});

  Future<String> deleteSurvey(int id);

  Future<String> reviewSurvey({
    required int id,
    required String action,
    String? reviewerNotes,
  });
}
