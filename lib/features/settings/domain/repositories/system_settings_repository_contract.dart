import '../entities/system_settings_entity.dart';

abstract interface class SystemSettingsRepositoryContract {
  Future<SystemSettingsEntity> fetchSettings();

  Future<String> saveSettings(SystemSettingsEntity settings);
}
