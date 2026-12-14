part of 'progress_report_bloc.dart';

class ProgressReportState {
  final List<ProjectModel> projects;
  final List<ProgressReportEntity> reports;
  final bool loading;
  final bool submitting;
  final bool fromCache;
  final String? error;

  const ProgressReportState({
    this.projects = const [],
    this.reports = const [],
    this.loading = true,
    this.submitting = false,
    this.fromCache = false,
    this.error,
  });

  ProgressReportState copyWith({
    List<ProjectModel>? projects,
    List<ProgressReportEntity>? reports,
    bool? loading,
    bool? submitting,
    bool? fromCache,
    String? error,
    bool clearError = false,
  }) {
    return ProgressReportState(
      projects: projects ?? this.projects,
      reports: reports ?? this.reports,
      loading: loading ?? this.loading,
      submitting: submitting ?? this.submitting,
      fromCache: fromCache ?? this.fromCache,
      error: clearError ? null : error ?? this.error,
    );
  }
}
