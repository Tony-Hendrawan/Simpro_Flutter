part of 'finance_bloc.dart';

abstract class FinanceEvent extends Equatable {
  const FinanceEvent();

  @override
  List<Object?> get props => [];
}

class FinanceLoadRequested extends FinanceEvent {
  final String type;
  final String search;
  final int? projectId;
  final String periodMode;
  final int? month;
  final int? year;
  final String? dateFrom;
  final String? dateTo;
  final String? category;
  final bool includeVoided;
  final Completer<void>? completer;

  const FinanceLoadRequested({
    required this.type,
    required this.search,
    this.projectId,
    this.periodMode = 'monthly',
    this.month,
    this.year,
    this.dateFrom,
    this.dateTo,
    this.category,
    this.includeVoided = true,
    this.completer,
  });

  @override
  List<Object?> get props => [
    type,
    search,
    projectId,
    periodMode,
    month,
    year,
    dateFrom,
    dateTo,
    category,
    includeVoided,
  ];
}

class FinanceVoidTransactionRequested extends FinanceEvent {
  final int id;
  final String reason;
  final Completer<String>? completer;

  const FinanceVoidTransactionRequested({
    required this.id,
    required this.reason,
    this.completer,
  });

  @override
  List<Object?> get props => [id, reason];
}

class FinanceUpdateExtraDataRequested extends FinanceEvent {
  final int id;
  final String fieldKey;
  final String fieldValue;
  final Completer<String>? completer;

  const FinanceUpdateExtraDataRequested({
    required this.id,
    required this.fieldKey,
    required this.fieldValue,
    this.completer,
  });

  @override
  List<Object?> get props => [id, fieldKey, fieldValue];
}
