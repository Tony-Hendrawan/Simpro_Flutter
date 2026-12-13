import 'package:equatable/equatable.dart';

abstract class SurveysEvent extends Equatable {
  const SurveysEvent();

  @override
  List<Object?> get props => [];
}

class SurveysLoadRequested extends SurveysEvent {
  final String status;
  final String search;
  final bool approvalsMode;

  const SurveysLoadRequested({
    required this.status,
    required this.search,
    this.approvalsMode = false,
  });

  @override
  List<Object?> get props => [status, search, approvalsMode];
}
