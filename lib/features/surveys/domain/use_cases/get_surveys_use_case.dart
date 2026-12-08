import '../entities/surveys_fetch_result.dart';
import '../repositories/surveys_repository_contract.dart';

class GetSurveysUseCase {
  final SurveysRepositoryContract _repository;

  const GetSurveysUseCase(this._repository);

  Future<SurveysFetchResult> call({
    String status = '',
    String search = '',
    bool approvalsMode = false,
  }) {
    return _repository.fetchSurveys(
      status: status,
      search: search,
      approvalsMode: approvalsMode,
    );
  }
}
