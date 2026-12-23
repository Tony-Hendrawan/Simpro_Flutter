part of 'profile_bloc.dart';

class ProfileState {
  final Authentication? user;
  final bool refreshing;
  final bool actionInProgress;
  final bool isOffline;
  final String? error;

  const ProfileState({
    this.user,
    this.refreshing = false,
    this.actionInProgress = false,
    this.isOffline = false,
    this.error,
  });

  ProfileState copyWith({
    Authentication? user,
    bool clearUser = false,
    bool? refreshing,
    bool? actionInProgress,
    bool? isOffline,
    String? error,
    bool clearError = false,
  }) {
    return ProfileState(
      user: clearUser ? null : user ?? this.user,
      refreshing: refreshing ?? this.refreshing,
      actionInProgress: actionInProgress ?? this.actionInProgress,
      isOffline: isOffline ?? this.isOffline,
      error: clearError ? null : error ?? this.error,
    );
  }
}
