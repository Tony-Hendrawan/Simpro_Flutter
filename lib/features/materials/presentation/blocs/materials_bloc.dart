import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/use_cases/get_materials_dashboard_use_case.dart';

class MaterialsState {
  final MaterialsDashboardData? data;
  final bool loading;
  final String? error;

  const MaterialsState({this.data, this.loading = true, this.error});
}

class MaterialsBloc extends Cubit<MaterialsState> {
  final GetMaterialsDashboardUseCase getDashboardUseCase;

  MaterialsBloc({required this.getDashboardUseCase})
    : super(const MaterialsState());

  Future<MaterialsState> load({
    required String search,
    required String stockStatus,
  }) async {
    emit(MaterialsState(data: state.data, loading: true));
    try {
      final data = await getDashboardUseCase(
        search: search,
        stockStatus: stockStatus,
      );
      emit(MaterialsState(data: data, loading: false));
    } catch (error) {
      emit(
        MaterialsState(
          data: state.data,
          loading: false,
          error: error.toString(),
        ),
      );
    }
    return state;
  }
}
