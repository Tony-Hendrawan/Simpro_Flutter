part of 'materials_bloc.dart';

abstract class MaterialsEvent extends Equatable {
  const MaterialsEvent();

  @override
  List<Object?> get props => [];
}

class MaterialsLoadRequested extends MaterialsEvent {
  final String search;
  final String stockStatus;
  final Completer<void>? completer;

  const MaterialsLoadRequested({
    required this.search,
    required this.stockStatus,
    this.completer,
  });

  @override
  List<Object?> get props => [search, stockStatus];
}
