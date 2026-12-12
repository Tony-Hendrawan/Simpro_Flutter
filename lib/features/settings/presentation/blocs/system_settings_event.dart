import 'package:equatable/equatable.dart';

import '../../domain/entities/system_settings_entity.dart';

abstract class SystemSettingsEvent extends Equatable {
  const SystemSettingsEvent();

  @override
  List<Object?> get props => [];
}

class SystemSettingsLoadRequested extends SystemSettingsEvent {
  const SystemSettingsLoadRequested();
}

class SystemSettingsSaveRequested extends SystemSettingsEvent {
  final SystemSettingsEntity settings;

  const SystemSettingsSaveRequested(this.settings);

  @override
  List<Object?> get props => [settings];
}
