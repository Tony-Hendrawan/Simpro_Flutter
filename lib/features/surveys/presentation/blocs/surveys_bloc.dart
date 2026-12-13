import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/use_cases/get_surveys_use_case.dart';
import 'surveys_event.dart';
import 'surveys_state.dart';

class SurveysBloc extends Bloc<SurveysEvent, SurveysState> {
  final GetSurveysUseCase _getSurveys;

  SurveysBloc(this._getSurveys) : super(const SurveysState()) {
    on<SurveysLoadRequested>(_onLoadRequested);
  }

  Future<void> load({
    required String status,
    required String search,
    bool approvalsMode = false,
  }) async {
    final completed = stream.firstWhere((state) => !state.loading);
    add(
      SurveysLoadRequested(
        status: status,
        search: search,
        approvalsMode: approvalsMode,
      ),
    );
    await completed;
  }

  Future<void> _onLoadRequested(
    SurveysLoadRequested event,
    Emitter<SurveysState> emit,
  ) async {
    emit(SurveysState(surveys: state.surveys, loading: true));
    try {
      final result = await _getSurveys(
        status: event.status,
        search: event.search,
        approvalsMode: event.approvalsMode,
      );
      emit(
        SurveysState(
          surveys: result.surveys,
          photoRequired: result.photoRequired,
          loading: false,
          fromCache: result.fromCache,
        ),
      );
    } catch (error) {
      emit(
        SurveysState(
          surveys: state.surveys,
          photoRequired: state.photoRequired,
          loading: false,
          fromCache: state.fromCache,
          error: error.toString(),
        ),
      );
    }
  }
}
