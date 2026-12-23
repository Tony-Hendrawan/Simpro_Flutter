part of 'survey_submission_bloc.dart';

class SurveySubmissionState {
  final List<ProjectModel> projects;
  final bool photoRequired;
  final bool loading;
  final String? error;

  const SurveySubmissionState({
    this.projects = const [],
    this.photoRequired = false,
    this.loading = true,
    this.error,
  });
}
