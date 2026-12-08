import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/invoices_fetch_result.dart';
import '../../domain/use_cases/get_invoices_use_case.dart';

class InvoicesState {
  final InvoicesFetchResult? result;
  final bool loading;
  final String? error;

  const InvoicesState({this.result, this.loading = true, this.error});
}

class InvoicesBloc extends Cubit<InvoicesState> {
  final GetInvoicesUseCase getInvoicesUseCase;
  int _request = 0;

  InvoicesBloc({required this.getInvoicesUseCase})
    : super(const InvoicesState());

  Future<InvoicesState> load({
    required String documentType,
    required String status,
    required String search,
  }) async {
    final request = ++_request;
    emit(InvoicesState(result: state.result, loading: true));
    try {
      final result = await getInvoicesUseCase(
        documentType: documentType,
        status: status,
        search: search,
      );
      if (request == _request) {
        emit(InvoicesState(result: result, loading: false));
      }
    } catch (error) {
      if (request == _request) {
        emit(
          InvoicesState(
            result: state.result,
            loading: false,
            error: error.toString(),
          ),
        );
      }
    }
    return state;
  }
}
