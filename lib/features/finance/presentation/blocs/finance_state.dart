part of 'finance_bloc.dart';

class FinanceState {
  final FinanceDashboardResult? result;
  final bool loading;

  const FinanceState({this.result, this.loading = true});

  FinanceDashboardEntity get data =>
      result?.finance ?? const FinanceDashboardEntity();

  String? get error => result?.financeError;
}
