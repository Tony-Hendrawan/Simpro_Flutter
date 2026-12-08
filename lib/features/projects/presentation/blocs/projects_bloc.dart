import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/use_cases/get_projects_use_case.dart';
import 'projects_event.dart';
import 'projects_state.dart';

class ProjectsBloc extends Bloc<ProjectsEvent, ProjectsState> {
  final GetProjectsUseCase _getProjects;

  ProjectsBloc(this._getProjects) : super(const ProjectsState()) {
    on<ProjectsLoadRequested>(_onLoadRequested);
  }

  Future<void> load({required String search, required String status}) async {
    final completed = stream.firstWhere((state) => !state.loading);
    add(ProjectsLoadRequested(search: search, status: status));
    await completed;
  }

  Future<void> _onLoadRequested(
    ProjectsLoadRequested event,
    Emitter<ProjectsState> emit,
  ) async {
    emit(
      ProjectsState(
        projects: state.projects,
        loading: true,
        fromCache: state.fromCache,
      ),
    );
    try {
      final result = await _getProjects(
        search: event.search,
        status: event.status,
      );
      emit(
        ProjectsState(
          projects: result.projects,
          loading: false,
          fromCache: result.fromCache,
        ),
      );
    } catch (error) {
      emit(
        ProjectsState(
          projects: state.projects,
          loading: false,
          fromCache: state.fromCache,
          error: error.toString(),
        ),
      );
    }
  }
}
