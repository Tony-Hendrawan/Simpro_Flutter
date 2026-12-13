import 'survey_entity.dart';

class SurveysFetchResult {
  final List<SurveyEntity> surveys;
  final bool photoRequired;
  final bool fromCache;

  const SurveysFetchResult({
    required this.surveys,
    this.photoRequired = false,
    this.fromCache = false,
  });
}
