import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/use_cases/get_progress_reports_use_case.dart';
import 'progress_history_event.dart';
import 'progress_history_state.dart';

class ProgressHistoryBloc
    extends Bloc<ProgressHistoryEvent, ProgressHistoryState> {
  final GetProgressReportsUseCase _getProgressReports;

  ProgressHistoryBloc(this._getProgressReports)
    : super(const ProgressHistoryState()) {
    on<ProgressHistoryLoadRequested>(_onLoadRequested);
  }

  Future<void> load(String search) async {
    final completed = stream.firstWhere((state) => !state.loading);
    add(ProgressHistoryLoadRequested(search));
    await completed;
  }

  Future<void> _onLoadRequested(
    ProgressHistoryLoadRequested event,
    Emitter<ProgressHistoryState> emit,
  ) async {
    emit(ProgressHistoryState(reports: state.reports, loading: true));
    try {
      final result = await _getProgressReports(search: event.search);
      emit(ProgressHistoryState(reports: result.reports, loading: false));
    } catch (error) {
      emit(
        ProgressHistoryState(
          reports: state.reports,
          loading: false,
          error: error.toString(),
        ),
      );
    }
  }
}
