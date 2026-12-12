import 'package:equatable/equatable.dart';

abstract class MaterialRequestsEvent extends Equatable {
  const MaterialRequestsEvent();

  @override
  List<Object?> get props => [];
}

class MaterialRequestsLoadRequested extends MaterialRequestsEvent {
  final String status;
  final String search;
  final bool approvalsMode;

  const MaterialRequestsLoadRequested({
    required this.status,
    required this.search,
    this.approvalsMode = false,
  });

  @override
  List<Object?> get props => [status, search, approvalsMode];
}
