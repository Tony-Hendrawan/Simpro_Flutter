import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../material_requests/domain/entities/material_request_entity.dart';
import '../../domain/entities/material_entity.dart';
import '../../domain/entities/material_transaction_entity.dart';
import '../../domain/use_cases/get_materials_dashboard_use_case.dart';

part 'materials_event.dart';
part 'materials_state.dart';

class MaterialsBloc extends Bloc<MaterialsEvent, MaterialsState> {
  final GetMaterialsDashboardUseCase getDashboardUseCase;
  int _loadSequence = 0;

  MaterialsBloc({required this.getDashboardUseCase})
    : super(const MaterialsState()) {
    on<MaterialsLoadRequested>(_onLoadRequested);
  }

  Future<MaterialsState> load({
    required String search,
    required String stockStatus,
  }) async {
    final completer = Completer<void>();
    add(
      MaterialsLoadRequested(
        search: search,
        stockStatus: stockStatus,
        completer: completer,
      ),
    );
    await completer.future;
    return state;
  }

  Future<void> _onLoadRequested(
    MaterialsLoadRequested event,
    Emitter<MaterialsState> emit,
  ) async {
    final sequence = ++_loadSequence;
    emit(MaterialsState(data: state.data, loading: true));
    try {
      final data = await getDashboardUseCase(
        search: event.search,
        stockStatus: event.stockStatus,
      );
      if (sequence == _loadSequence) {
        emit(MaterialsState(data: data, loading: false));
      }
    } catch (error) {
      if (sequence == _loadSequence) {
        emit(
          MaterialsState(
            data: state.data,
            loading: false,
            error: error.toString(),
          ),
        );
      }
    } finally {
      event.completer?.complete();
    }
  }
}
