import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/use_cases/get_finance_dashboard_use_case.dart';

class FinanceState {
  final FinanceDashboardResult? result;
  final bool loading;

  const FinanceState({this.result, this.loading = true});
}

class FinanceBloc extends Cubit<FinanceState> {
  final GetFinanceDashboardUseCase getDashboardUseCase;

  FinanceBloc({required this.getDashboardUseCase})
    : super(const FinanceState());

  Future<FinanceState> load({
    required String type,
    required String search,
  }) async {
    emit(FinanceState(result: state.result, loading: true));
    try {
      final result = await getDashboardUseCase(type: type, search: search);
      emit(FinanceState(result: result, loading: false));
    } catch (error) {
      emit(
        FinanceState(
          result: FinanceDashboardResult(financeError: error.toString()),
          loading: false,
        ),
      );
    }
    return state;
  }
}
