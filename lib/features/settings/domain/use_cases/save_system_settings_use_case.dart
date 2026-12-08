import '../entities/system_settings_entity.dart';
import '../repositories/system_settings_repository_contract.dart';

class SaveSystemSettingsUseCase {
  final SystemSettingsRepositoryContract _repository;

  const SaveSystemSettingsUseCase(this._repository);

  Future<String> call(SystemSettingsEntity settings) {
    return _repository.saveSettings(settings);
  }
}
