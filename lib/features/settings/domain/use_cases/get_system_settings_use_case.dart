import '../entities/system_settings_entity.dart';
import '../repositories/system_settings_repository_contract.dart';

class GetSystemSettingsUseCase {
  final SystemSettingsRepositoryContract _repository;

  const GetSystemSettingsUseCase(this._repository);

  Future<SystemSettingsEntity> call() => _repository.fetchSettings();
}
