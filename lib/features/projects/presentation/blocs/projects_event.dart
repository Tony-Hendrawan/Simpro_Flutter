import 'package:equatable/equatable.dart';

abstract class ProjectsEvent extends Equatable {
  const ProjectsEvent();

  @override
  List<Object?> get props => [];
}

class ProjectsLoadRequested extends ProjectsEvent {
  final String search;
  final String status;

  const ProjectsLoadRequested({required this.search, required this.status});

  @override
  List<Object?> get props => [search, status];
}
