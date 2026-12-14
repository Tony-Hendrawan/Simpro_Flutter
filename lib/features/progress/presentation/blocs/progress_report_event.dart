part of 'progress_report_bloc.dart';

abstract class ProgressReportEvent extends Equatable {
  const ProgressReportEvent();

  @override
  List<Object?> get props => [];
}

class ProgressReportLoadRequested extends ProgressReportEvent {
  final Completer<void>? completer;

  const ProgressReportLoadRequested({this.completer});
}

class ProgressReportSubmitRequested extends ProgressReportEvent {
  final int projectId;
  final String projectName;
  final int newProgress;
  final String notes;
  final List<ApiFile> photoFiles;
  final Completer<EnqueueOutcome>? completer;

  const ProgressReportSubmitRequested({
    required this.projectId,
    required this.projectName,
    required this.newProgress,
    required this.notes,
    this.photoFiles = const [],
    this.completer,
  });

  @override
  List<Object?> get props => [projectId, projectName, newProgress, notes];
}
