part of 'profile_bloc.dart';

abstract class ProfileEvent extends Equatable {
  const ProfileEvent();

  @override
  List<Object?> get props => [];
}

class ProfileLoadRequested extends ProfileEvent {
  const ProfileLoadRequested();
}

class ProfileRefreshRequested extends ProfileEvent {
  final Completer<Either<String, Authentication>>? completer;

  const ProfileRefreshRequested({this.completer});

  @override
  List<Object?> get props => [];
}

class ProfileUpdateRequested extends ProfileEvent {
  final String name;
  final String? email;
  final Completer<Either<String, Authentication>>? completer;

  const ProfileUpdateRequested({
    required this.name,
    this.email,
    this.completer,
  });

  @override
  List<Object?> get props => [name, email];
}

class ProfilePasswordUpdateRequested extends ProfileEvent {
  final String currentPassword;
  final String newPassword;
  final String newPasswordConfirmation;
  final Completer<Either<String, String>>? completer;

  const ProfilePasswordUpdateRequested({
    required this.currentPassword,
    required this.newPassword,
    required this.newPasswordConfirmation,
    this.completer,
  });

  @override
  List<Object?> get props => [
    currentPassword,
    newPassword,
    newPasswordConfirmation,
  ];
}

class ProfileLogoutRequested extends ProfileEvent {
  final Completer<void>? completer;

  const ProfileLogoutRequested({this.completer});

  @override
  List<Object?> get props => [];
}
