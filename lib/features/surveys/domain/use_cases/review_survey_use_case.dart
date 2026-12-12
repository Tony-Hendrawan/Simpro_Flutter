import '../repositories/surveys_repository_contract.dart';

class ReviewSurveyUseCase {
  final SurveysRepositoryContract _repository;

  const ReviewSurveyUseCase(this._repository);

  Future<String> call({
    required int id,
    required String action,
    String? reviewerNotes,
  }) {
    return _repository.reviewSurvey(
      id: id,
      action: action,
      reviewerNotes: reviewerNotes,
    );
  }
}
