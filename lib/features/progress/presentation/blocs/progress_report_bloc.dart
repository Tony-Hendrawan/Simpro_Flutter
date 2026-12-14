import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../domain/entities/progress_report_entity.dart';
import '../../domain/use_cases/get_progress_reports_use_case.dart';
import '../../domain/use_cases/submit_progress_use_case.dart';

part 'progress_report_event.dart';
part 'progress_report_state.dart';

class ProgressReportBloc
    extends Bloc<ProgressReportEvent, ProgressReportState> {
  final GetProgressReportsUseCase getReportsUseCase;
  final SubmitProgressUseCase submitProgressUseCase;
  final ProjectsRepository projectsRepository;

  ProgressReportBloc({
    required this.getReportsUseCase,
    required this.submitProgressUseCase,
    required this.projectsRepository,
  }) : super(const ProgressReportState()) {
    on<ProgressReportLoadRequested>(_onLoadRequested);
    on<ProgressReportSubmitRequested>(_onSubmitRequested);
  }

  Future<ProgressReportState> load() async {
    final completer = Completer<void>();
    add(ProgressReportLoadRequested(completer: completer));
    await completer.future;
    return state;
  }

  Future<EnqueueOutcome> submit({
    required int projectId,
    required String projectName,
    required int newProgress,
    required String notes,
    List<ApiFile> photoFiles = const [],
  }) {
    final completer = Completer<EnqueueOutcome>();
    add(
      ProgressReportSubmitRequested(
        projectId: projectId,
        projectName: projectName,
        newProgress: newProgress,
        notes: notes,
        photoFiles: photoFiles,
        completer: completer,
      ),
    );
    return completer.future;
  }

  Future<void> _onLoadRequested(
    ProgressReportLoadRequested event,
    Emitter<ProgressReportState> emit,
  ) async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      List<ProjectModel> projects = const [];
      try {
        final projRes = await projectsRepository.fetchProjects();
        projects = projRes.projects
            .where((p) => p.status != 'selesai' && p.status != 'tertunda')
            .toList();
      } catch (_) {
        final cached = await projectsRepository.readCached();
        if (cached != null) {
          projects = cached.projects
              .where((p) => p.status != 'selesai' && p.status != 'tertunda')
              .toList();
        }
      }

      final progRes = await getReportsUseCase();
      emit(
        state.copyWith(
          projects: projects,
          reports: progRes.reports,
          fromCache: progRes.fromCache,
          loading: false,
          clearError: true,
        ),
      );
    } catch (e) {
      emit(state.copyWith(loading: false, error: e.toString()));
    } finally {
      event.completer?.complete();
    }
  }

  Future<void> _onSubmitRequested(
    ProgressReportSubmitRequested event,
    Emitter<ProgressReportState> emit,
  ) async {
    emit(state.copyWith(submitting: true));
    try {
      final outcome = await submitProgressUseCase(
        projectId: event.projectId,
        projectName: event.projectName,
        newProgress: event.newProgress,
        notes: event.notes,
        photoFiles: event.photoFiles,
      );
      emit(state.copyWith(submitting: false));
      event.completer?.complete(outcome);
    } catch (error, stackTrace) {
      emit(state.copyWith(submitting: false));
      event.completer?.completeError(error, stackTrace);
    }
  }
}
