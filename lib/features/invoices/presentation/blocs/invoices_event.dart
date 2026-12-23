part of 'invoices_bloc.dart';

abstract class InvoicesEvent extends Equatable {
  const InvoicesEvent();

  @override
  List<Object?> get props => [];
}

class InvoicesLoadRequested extends InvoicesEvent {
  final String documentType;
  final String status;
  final String search;
  final Completer<void>? completer;

  const InvoicesLoadRequested({
    required this.documentType,
    required this.status,
    required this.search,
    this.completer,
  });

  @override
  List<Object?> get props => [documentType, status, search];
}

class InvoicesTogglePaidRequested extends InvoicesEvent {
  final int id;
  final Completer<String>? completer;

  const InvoicesTogglePaidRequested(this.id, {this.completer});

  @override
  List<Object?> get props => [id];
}

class InvoicesArchiveRequested extends InvoicesEvent {
  final int id;
  final Completer<String>? completer;

  const InvoicesArchiveRequested(this.id, {this.completer});

  @override
  List<Object?> get props => [id];
}

class InvoicesRevokeRequested extends InvoicesEvent {
  final int id;
  final String? reason;
  final Completer<String>? completer;

  const InvoicesRevokeRequested(this.id, {this.reason, this.completer});

  @override
  List<Object?> get props => [id, reason];
}

class InvoicesDeleteRequested extends InvoicesEvent {
  final int id;
  final Completer<String>? completer;

  const InvoicesDeleteRequested(this.id, {this.completer});

  @override
  List<Object?> get props => [id];
}
