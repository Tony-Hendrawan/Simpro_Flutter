import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/finance_dashboard_entity.dart';
import '../../domain/use_cases/get_finance_dashboard_use_case.dart';
import '../../domain/use_cases/update_finance_extra_data_use_case.dart';
import '../../domain/use_cases/void_finance_transaction_use_case.dart';

part 'finance_event.dart';
part 'finance_state.dart';

class FinanceBloc extends Bloc<FinanceEvent, FinanceState> {
  final GetFinanceDashboardUseCase getDashboardUseCase;
  final VoidFinanceTransactionUseCase? voidTransactionUseCase;
  final UpdateFinanceExtraDataUseCase? updateExtraDataUseCase;
  int _loadSequence = 0;

  FinanceBloc({
    required this.getDashboardUseCase,
    this.voidTransactionUseCase,
    this.updateExtraDataUseCase,
  }) : super(const FinanceState()) {
    on<FinanceLoadRequested>(_onLoadRequested);
    on<FinanceVoidTransactionRequested>(_onVoidRequested);
    on<FinanceUpdateExtraDataRequested>(_onUpdateExtraDataRequested);
  }

  Future<FinanceState> load({
    required String type,
    required String search,
    int? projectId,
    String periodMode = 'monthly',
    int? month,
    int? year,
    String? dateFrom,
    String? dateTo,
    String? category,
    bool includeVoided = true,
  }) async {
    final completer = Completer<void>();
    add(
      FinanceLoadRequested(
        type: type,
        search: search,
        projectId: projectId,
        periodMode: periodMode,
        month: month,
        year: year,
        dateFrom: dateFrom,
        dateTo: dateTo,
        category: category,
        includeVoided: includeVoided,
        completer: completer,
      ),
    );
    await completer.future;
    return state;
  }

  Future<String> voidTransaction(int id, String reason) {
    final completer = Completer<String>();
    add(
      FinanceVoidTransactionRequested(
        id: id,
        reason: reason,
        completer: completer,
      ),
    );
    return completer.future;
  }

  Future<String> updateExtraData(
    int id, {
    required String fieldKey,
    required String fieldValue,
  }) {
    final completer = Completer<String>();
    add(
      FinanceUpdateExtraDataRequested(
        id: id,
        fieldKey: fieldKey,
        fieldValue: fieldValue,
        completer: completer,
      ),
    );
    return completer.future;
  }

  Future<void> _onLoadRequested(
    FinanceLoadRequested event,
    Emitter<FinanceState> emit,
  ) async {
    final sequence = ++_loadSequence;
    emit(FinanceState(result: state.result, loading: true));
    try {
      final result = await getDashboardUseCase(
        type: event.type,
        search: event.search,
        projectId: event.projectId,
        periodMode: event.periodMode,
        month: event.month,
        year: event.year,
        dateFrom: event.dateFrom,
        dateTo: event.dateTo,
        category: event.category,
        includeVoided: event.includeVoided,
      );
      if (sequence == _loadSequence) {
        emit(FinanceState(result: result, loading: false));
      }
    } catch (error) {
      if (sequence == _loadSequence) {
        emit(
          FinanceState(
            result: FinanceDashboardResult(
              finance: state.result?.finance,
              financeError: error.toString(),
            ),
            loading: false,
          ),
        );
      }
    } finally {
      event.completer?.complete();
    }
  }

  Future<void> _onVoidRequested(
    FinanceVoidTransactionRequested event,
    Emitter<FinanceState> emit,
  ) async {
    try {
      final useCase = voidTransactionUseCase;
      if (useCase == null) {
        throw StateError('VoidFinanceTransactionUseCase belum tersedia.');
      }
      final msg = await useCase(event.id, event.reason);
      event.completer?.complete(msg);
    } catch (error, stackTrace) {
      event.completer?.completeError(error, stackTrace);
    }
  }

  Future<void> _onUpdateExtraDataRequested(
    FinanceUpdateExtraDataRequested event,
    Emitter<FinanceState> emit,
  ) async {
    try {
      final useCase = updateExtraDataUseCase;
      if (useCase == null) {
        throw StateError('UpdateFinanceExtraDataUseCase belum tersedia.');
      }
      final msg = await useCase(
        event.id,
        fieldKey: event.fieldKey,
        fieldValue: event.fieldValue,
      );
      event.completer?.complete(msg);
    } catch (error, stackTrace) {
      event.completer?.completeError(error, stackTrace);
    }
  }
}
