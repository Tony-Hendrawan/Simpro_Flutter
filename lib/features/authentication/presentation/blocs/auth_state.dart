import 'package:equatable/equatable.dart';
import '../../domain/entities/auth_error.dart';
import '../../domain/entities/authentication.dart';

abstract class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {
  const AuthInitial();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class AuthSuccess extends AuthState {
  final Authentication user;

  const AuthSuccess(this.user);

  @override
  List<Object?> get props => [user];
}

class AuthFailure extends AuthState {
  final AuthError error;

  const AuthFailure(this.error);

  @override
  List<Object?> get props => [error];
}
