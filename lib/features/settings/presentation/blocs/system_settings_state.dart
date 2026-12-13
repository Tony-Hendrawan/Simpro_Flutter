import 'package:equatable/equatable.dart';

import '../../domain/entities/system_settings_entity.dart';

class SystemSettingsState extends Equatable {
  final SystemSettingsEntity? settings;
  final bool loading;
  final bool saving;
  final String? error;
  final String? feedback;
  final bool feedbackSuccess;
  final int feedbackId;

  const SystemSettingsState({
    this.settings,
    this.loading = true,
    this.saving = false,
    this.error,
    this.feedback,
    this.feedbackSuccess = false,
    this.feedbackId = 0,
  });

  SystemSettingsState copyWith({
    SystemSettingsEntity? settings,
    bool? loading,
    bool? saving,
    String? error,
    bool clearError = false,
    String? feedback,
    bool? feedbackSuccess,
    int? feedbackId,
  }) {
    return SystemSettingsState(
      settings: settings ?? this.settings,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      error: clearError ? null : error ?? this.error,
      feedback: feedback,
      feedbackSuccess: feedbackSuccess ?? this.feedbackSuccess,
      feedbackId: feedbackId ?? this.feedbackId,
    );
  }

  @override
  List<Object?> get props => [
    settings,
    loading,
    saving,
    error,
    feedback,
    feedbackSuccess,
    feedbackId,
  ];
}
