import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/use_cases/get_material_requests_use_case.dart';
import 'material_requests_event.dart';
import 'material_requests_state.dart';

class MaterialRequestsBloc
    extends Bloc<MaterialRequestsEvent, MaterialRequestsState> {
  final GetMaterialRequestsUseCase _getRequests;

  MaterialRequestsBloc(this._getRequests)
    : super(const MaterialRequestsState()) {
    on<MaterialRequestsLoadRequested>(_onLoadRequested);
  }

  Future<void> load({
    required String status,
    required String search,
    bool approvalsMode = false,
  }) async {
    final completed = stream.firstWhere((state) => !state.loading);
    add(
      MaterialRequestsLoadRequested(
        status: status,
        search: search,
        approvalsMode: approvalsMode,
      ),
    );
    await completed;
  }

  Future<void> _onLoadRequested(
    MaterialRequestsLoadRequested event,
    Emitter<MaterialRequestsState> emit,
  ) async {
    emit(
      MaterialRequestsState(
        requests: state.requests,
        loading: true,
        fromCache: state.fromCache,
      ),
    );
    try {
      final result = await _getRequests(
        status: event.status,
        search: event.search,
        approvalsMode: event.approvalsMode,
      );
      emit(
        MaterialRequestsState(
          requests: result.requests,
          loading: false,
          fromCache: result.fromCache,
        ),
      );
    } catch (error) {
      emit(
        MaterialRequestsState(
          requests: state.requests,
          loading: false,
          fromCache: state.fromCache,
          error: error.toString(),
        ),
      );
    }
  }
}
