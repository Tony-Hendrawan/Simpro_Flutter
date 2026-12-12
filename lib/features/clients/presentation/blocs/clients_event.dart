import 'package:equatable/equatable.dart';

abstract class ClientsEvent extends Equatable {
  const ClientsEvent();

  @override
  List<Object?> get props => [];
}

class ClientsLoadRequested extends ClientsEvent {
  final String search;
  final String category;

  const ClientsLoadRequested({required this.search, required this.category});

  @override
  List<Object?> get props => [search, category];
}
