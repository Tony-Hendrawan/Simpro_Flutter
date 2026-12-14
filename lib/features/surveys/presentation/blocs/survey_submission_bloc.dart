import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../projects/data/models/project_model.dart';
import '../../../projects/data/repositories/projects_repository.dart';
import '../../domain/entities/surveys_fetch_result.dart';
import '../../domain/use_cases/get_surveys_use_case.dart';

part 'survey_submission_event.dart';
part 'survey_submission_state.dart';

class SurveySubmissionBloc
    extends Bloc<SurveySubmissionEvent, SurveySubmissionState> {
  final GetSurveysUseCase getSurveysUseCase;
  final ProjectsRepository projectsRepository;

  SurveySubmissionBloc({
    required this.getSurveysUseCase,
    required this.projectsRepository,
  }) : super(const SurveySubmissionState()) {
    on<SurveySubmissionLoadRequested>(_onLoadRequested);
  }

  Future<SurveySubmissionState> load() async {
    final completer = Completer<void>();
    add(SurveySubmissionLoadRequested(completer: completer));
    await completer.future;
    return state;
  }

  Future<void> _onLoadRequested(
    SurveySubmissionLoadRequested event,
    Emitter<SurveySubmissionState> emit,
  ) async {
    emit(
      SurveySubmissionState(
        projects: state.projects,
        photoRequired: state.photoRequired,
        loading: true,
      ),
    );
    try {
      final projFuture = projectsRepository
          .fetchProjects()
          .then<List<ProjectModel>?>((res) => res.projects)
          .catchError((Object _) => null);
      final metaFuture = getSurveysUseCase
          .call()
          .then<SurveysFetchResult?>((res) => res)
          .catchError((Object _) => null);

      var projects = await projFuture;
      projects ??= (await projectsRepository.readCached())?.projects;
      final meta = await metaFuture;

      emit(
        SurveySubmissionState(
          projects: (projects ?? const [])
              .where((p) => p.status != 'selesai' && p.status != 'tertunda')
              .toList(),
          photoRequired: meta?.photoRequired ?? false,
          loading: false,
        ),
      );
    } catch (e) {
      emit(
        SurveySubmissionState(
          projects: state.projects,
          photoRequired: state.photoRequired,
          loading: false,
          error: e.toString(),
        ),
      );
    } finally {
      event.completer?.complete();
    }
  }
}
