import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/invoices_repository.dart'
    show InvoicesRepository;
import '../../domain/entities/company_document_entity.dart';
import '../../domain/entities/invoices_fetch_result.dart';
import '../../domain/use_cases/get_invoices_use_case.dart';
import '../../domain/use_cases/manage_invoice_use_case.dart';
import '../../domain/use_cases/toggle_invoice_paid_use_case.dart';

part 'invoices_event.dart';
part 'invoices_state.dart';

class InvoicesBloc extends Bloc<InvoicesEvent, InvoicesState> {
  final GetInvoicesUseCase getInvoicesUseCase;
  final ToggleInvoicePaidUseCase? togglePaidUseCase;
  final ManageInvoiceUseCase? manageInvoiceUseCase;
  int _request = 0;

  InvoicesBloc({
    required this.getInvoicesUseCase,
    this.togglePaidUseCase,
    this.manageInvoiceUseCase,
  }) : super(const InvoicesState()) {
    on<InvoicesLoadRequested>(_onLoadRequested);
    on<InvoicesTogglePaidRequested>(_onTogglePaidRequested);
    on<InvoicesArchiveRequested>(_onArchiveRequested);
    on<InvoicesRevokeRequested>(_onRevokeRequested);
    on<InvoicesDeleteRequested>(_onDeleteRequested);
  }

  Future<InvoicesState> load({
    required String documentType,
    required String status,
    required String search,
  }) async {
    final completer = Completer<void>();
    add(
      InvoicesLoadRequested(
        documentType: documentType,
        status: status,
        search: search,
        completer: completer,
      ),
    );
    await completer.future;
    return state;
  }

  Future<String> togglePaid(int id) {
    final completer = Completer<String>();
    add(InvoicesTogglePaidRequested(id, completer: completer));
    return completer.future;
  }

  Future<String> archive(int id) {
    final completer = Completer<String>();
    add(InvoicesArchiveRequested(id, completer: completer));
    return completer.future;
  }

  Future<String> revoke(int id, {String? reason}) {
    final completer = Completer<String>();
    add(InvoicesRevokeRequested(id, reason: reason, completer: completer));
    return completer.future;
  }

  Future<String> deleteDocument(int id) {
    final completer = Completer<String>();
    add(InvoicesDeleteRequested(id, completer: completer));
    return completer.future;
  }

  Future<CompanyDocumentEntity> detail(int id) {
    final useCase = manageInvoiceUseCase;
    if (useCase == null) {
      return Future.error(StateError('ManageInvoiceUseCase belum tersedia.'));
    }
    return useCase.detail(id);
  }

  Future<void> _onLoadRequested(
    InvoicesLoadRequested event,
    Emitter<InvoicesState> emit,
  ) async {
    final request = ++_request;
    emit(InvoicesState(result: state.result, loading: true));
    try {
      final result = await getInvoicesUseCase(
        documentType: event.documentType,
        status: event.status,
        search: event.search,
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
    } finally {
      event.completer?.complete();
    }
  }

  Future<void> _onTogglePaidRequested(
    InvoicesTogglePaidRequested event,
    Emitter<InvoicesState> emit,
  ) async {
    try {
      final useCase = togglePaidUseCase;
      if (useCase == null) {
        throw StateError('ToggleInvoicePaidUseCase belum tersedia.');
      }
      final res = await useCase(event.id);
      event.completer?.complete(res.message);
    } catch (error, stackTrace) {
      event.completer?.completeError(error, stackTrace);
    }
  }

  Future<void> _onArchiveRequested(
    InvoicesArchiveRequested event,
    Emitter<InvoicesState> emit,
  ) async {
    try {
      final useCase = manageInvoiceUseCase;
      if (useCase == null) {
        throw StateError('ManageInvoiceUseCase belum tersedia.');
      }
      final msg = await useCase.archive(event.id);
      event.completer?.complete(msg);
    } catch (error, stackTrace) {
      event.completer?.completeError(error, stackTrace);
    }
  }

  Future<void> _onRevokeRequested(
    InvoicesRevokeRequested event,
    Emitter<InvoicesState> emit,
  ) async {
    try {
      final useCase = manageInvoiceUseCase;
      if (useCase == null) {
        throw StateError('ManageInvoiceUseCase belum tersedia.');
      }
      final res = await useCase.revoke(event.id, reason: event.reason);
      event.completer?.complete(res.message);
    } catch (error, stackTrace) {
      event.completer?.completeError(error, stackTrace);
    }
  }

  Future<void> _onDeleteRequested(
    InvoicesDeleteRequested event,
    Emitter<InvoicesState> emit,
  ) async {
    try {
      final useCase = manageInvoiceUseCase;
      if (useCase == null) {
        throw StateError('ManageInvoiceUseCase belum tersedia.');
      }
      final msg = await useCase.delete(event.id);
      event.completer?.complete(msg);
    } catch (error, stackTrace) {
      event.completer?.completeError(error, stackTrace);
    }
  }
}
