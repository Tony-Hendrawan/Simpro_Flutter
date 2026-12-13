import 'package:equatable/equatable.dart';

abstract class EquipmentsEvent extends Equatable {
  const EquipmentsEvent();

  @override
  List<Object?> get props => [];
}

class EquipmentsLoadRequested extends EquipmentsEvent {
  final int requestId;
  final String status;
  final String search;

  const EquipmentsLoadRequested({
    required this.requestId,
    required this.status,
    required this.search,
  });

  @override
  List<Object?> get props => [requestId, status, search];
}
