import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';

import '../../../authentication/domain/entities/authentication.dart';
import '../../../authentication/domain/use_cases/get_current_user_use_case.dart';
import '../../../authentication/domain/use_cases/logout_use_case.dart';
import '../../../authentication/domain/use_cases/refresh_profile_use_case.dart';
import '../../../authentication/domain/use_cases/update_password_use_case.dart';
import '../../../authentication/domain/use_cases/update_profile_use_case.dart';

part 'profile_event.dart';
part 'profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final GetCurrentUserUseCase getCurrentUser;
  final RefreshProfileUseCase refreshProfile;
  final UpdateProfileUseCase updateProfile;
  final UpdatePasswordUseCase updatePassword;
  final LogoutUseCase logout;

  ProfileBloc({
    required this.getCurrentUser,
    required this.refreshProfile,
    required this.updateProfile,
    required this.updatePassword,
    required this.logout,
  }) : super(const ProfileState()) {
    on<ProfileLoadRequested>(_onLoadRequested);
    on<ProfileRefreshRequested>(_onRefreshRequested);
    on<ProfileUpdateRequested>(_onUpdateRequested);
    on<ProfilePasswordUpdateRequested>(_onPasswordUpdateRequested);
    on<ProfileLogoutRequested>(_onLogoutRequested);
  }

  void load() => add(const ProfileLoadRequested());

  Future<Either<String, Authentication>> refresh() {
    final completer = Completer<Either<String, Authentication>>();
    add(ProfileRefreshRequested(completer: completer));
    return completer.future;
  }

  Future<Either<String, Authentication>> saveProfile({
    required String name,
    String? email,
  }) {
    final completer = Completer<Either<String, Authentication>>();
    add(ProfileUpdateRequested(name: name, email: email, completer: completer));
    return completer.future;
  }

  Future<Either<String, String>> savePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) {
    final completer = Completer<Either<String, String>>();
    add(
      ProfilePasswordUpdateRequested(
        currentPassword: currentPassword,
        newPassword: newPassword,
        newPasswordConfirmation: newPasswordConfirmation,
        completer: completer,
      ),
    );
    return completer.future;
  }

  Future<void> signOut() {
    final completer = Completer<void>();
    add(ProfileLogoutRequested(completer: completer));
    return completer.future;
  }

  Future<void> _onLoadRequested(
    ProfileLoadRequested event,
    Emitter<ProfileState> emit,
  ) async {
    final user = await getCurrentUser();
    emit(state.copyWith(user: user, clearError: true));
  }

  Future<void> _onRefreshRequested(
    ProfileRefreshRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(refreshing: true, clearError: true));
    final res = await refreshProfile();
    res.fold(
      (err) => emit(
        state.copyWith(refreshing: false, isOffline: true, error: err),
      ),
      (user) => emit(
        state.copyWith(
          user: user,
          refreshing: false,
          isOffline: false,
          clearError: true,
        ),
      ),
    );
    event.completer?.complete(res);
  }

  Future<void> _onUpdateRequested(
    ProfileUpdateRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(actionInProgress: true, clearError: true));
    final res = await updateProfile(name: event.name, email: event.email);
    res.fold(
      (err) => emit(state.copyWith(actionInProgress: false, error: err)),
      (user) => emit(
        state.copyWith(
          user: user,
          actionInProgress: false,
          isOffline: false,
          clearError: true,
        ),
      ),
    );
    event.completer?.complete(res);
  }

  Future<void> _onPasswordUpdateRequested(
    ProfilePasswordUpdateRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(actionInProgress: true, clearError: true));
    final res = await updatePassword(
      currentPassword: event.currentPassword,
      newPassword: event.newPassword,
      newPasswordConfirmation: event.newPasswordConfirmation,
    );
    res.fold(
      (err) => emit(state.copyWith(actionInProgress: false, error: err)),
      (_) => emit(state.copyWith(actionInProgress: false, clearError: true)),
    );
    event.completer?.complete(res);
  }

  Future<void> _onLogoutRequested(
    ProfileLogoutRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(state.copyWith(actionInProgress: true, clearError: true));
    await logout();
    emit(state.copyWith(actionInProgress: false, clearUser: true));
    event.completer?.complete();
  }
}
