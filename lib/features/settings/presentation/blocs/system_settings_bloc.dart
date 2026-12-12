import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/use_cases/get_system_settings_use_case.dart';
import '../../domain/use_cases/save_system_settings_use_case.dart';
import 'system_settings_event.dart';
import 'system_settings_state.dart';

class SystemSettingsBloc
    extends Bloc<SystemSettingsEvent, SystemSettingsState> {
  final GetSystemSettingsUseCase getSettingsUseCase;
  final SaveSystemSettingsUseCase saveSettingsUseCase;
  int _feedbackId = 0;

  SystemSettingsBloc({
    required this.getSettingsUseCase,
    required this.saveSettingsUseCase,
  }) : super(const SystemSettingsState()) {
    on<SystemSettingsLoadRequested>(_onLoad);
    on<SystemSettingsSaveRequested>(_onSave);
  }

  Future<void> _onLoad(
    SystemSettingsLoadRequested event,
    Emitter<SystemSettingsState> emit,
  ) async {
    emit(state.copyWith(loading: true, clearError: true, feedback: null));
    try {
      final settings = await getSettingsUseCase();
      emit(
        state.copyWith(settings: settings, loading: false, clearError: true),
      );
    } catch (error) {
      emit(state.copyWith(loading: false, error: error.toString()));
    }
  }

  Future<void> _onSave(
    SystemSettingsSaveRequested event,
    Emitter<SystemSettingsState> emit,
  ) async {
    emit(state.copyWith(saving: true, feedback: null));
    try {
      final message = await saveSettingsUseCase(event.settings);
      emit(
        state.copyWith(
          saving: false,
          feedback: message,
          feedbackSuccess: true,
          feedbackId: ++_feedbackId,
        ),
      );
    } catch (error) {
      emit(
        state.copyWith(
          saving: false,
          feedback: error.toString(),
          feedbackSuccess: false,
          feedbackId: ++_feedbackId,
        ),
      );
    }
  }
}
