import 'package:equatable/equatable.dart';

abstract class ProgressHistoryEvent extends Equatable {
  const ProgressHistoryEvent();

  @override
  List<Object?> get props => [];
}

class ProgressHistoryLoadRequested extends ProgressHistoryEvent {
  final String search;

  const ProgressHistoryLoadRequested(this.search);

  @override
  List<Object?> get props => [search];
}
