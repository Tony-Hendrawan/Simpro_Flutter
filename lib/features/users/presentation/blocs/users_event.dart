part of 'users_bloc.dart';

abstract class UsersEvent extends Equatable {
  const UsersEvent();

  @override
  List<Object?> get props => [];
}

class UsersLoadRequested extends UsersEvent {
  final bool isOwner;
  final String search;
  final Completer<void>? completer;

  const UsersLoadRequested({
    required this.isOwner,
    required this.search,
    this.completer,
  });

  @override
  List<Object?> get props => [isOwner, search];
}
