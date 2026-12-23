part of 'survey_submission_bloc.dart';

abstract class SurveySubmissionEvent extends Equatable {
  const SurveySubmissionEvent();

  @override
  List<Object?> get props => [];
}

class SurveySubmissionLoadRequested extends SurveySubmissionEvent {
  final Completer<void>? completer;

  const SurveySubmissionLoadRequested({this.completer});
}
