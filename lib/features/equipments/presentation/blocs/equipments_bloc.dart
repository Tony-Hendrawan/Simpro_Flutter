import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/equipment_rental_entity.dart';
import '../../domain/entities/equipments_fetch_result.dart';
import '../../domain/use_cases/get_equipment_rentals_use_case.dart';
import '../../domain/use_cases/get_equipments_use_case.dart';
import 'equipments_event.dart';
import 'equipments_state.dart';

class EquipmentsBloc extends Bloc<EquipmentsEvent, EquipmentsState> {
  final GetEquipmentsUseCase getEquipmentsUseCase;
  final GetEquipmentRentalsUseCase getRentalsUseCase;
  int _loadSequence = 0;

  EquipmentsBloc({
    required this.getEquipmentsUseCase,
    required this.getRentalsUseCase,
  }) : super(const EquipmentsState()) {
    on<EquipmentsLoadRequested>(_onLoad);
  }

  Future<EquipmentsState> load({
    required String status,
    required String search,
  }) async {
    final requestId = ++_loadSequence;
    final completion = stream.firstWhere(
      (next) => next.completedLoadId == requestId,
    );
    add(
      EquipmentsLoadRequested(
        requestId: requestId,
        status: status,
        search: search,
      ),
    );
    return completion;
  }

  Future<void> _onLoad(
    EquipmentsLoadRequested event,
    Emitter<EquipmentsState> emit,
  ) async {
    if (event.requestId == _loadSequence) {
      emit(
        state.copyWith(
          loading: true,
          clearError: true,
          clearRentalsError: true,
        ),
      );
    }

    EquipmentsFetchResult? equipmentResult;
    List<EquipmentRentalEntity>? rentalsResult;
    Object? equipmentError;
    Object? rentalsError;

    try {
      equipmentResult = await getEquipmentsUseCase(
        status: event.status,
        search: event.search,
      );
    } catch (error) {
      equipmentError = error;
    }

    try {
      rentalsResult = await getRentalsUseCase();
    } catch (error) {
      rentalsError = error;
    }

    if (event.requestId != _loadSequence) {
      emit(state.copyWith(completedLoadId: event.requestId));
      return;
    }

    emit(
      state.copyWith(
        equipments: equipmentResult?.equipments,
        rentals: rentalsResult,
        fromCache: equipmentResult?.fromCache,
        loading: false,
        error: equipmentError?.toString(),
        rentalsError: rentalsError?.toString(),
        completedLoadId: event.requestId,
      ),
    );
  }
}
