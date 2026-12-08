import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../domain/entities/system_settings_entity.dart';
import '../../domain/repositories/system_settings_repository_contract.dart';

class SystemSettingsRepository implements SystemSettingsRepositoryContract {
  @override
  Future<SystemSettingsEntity> fetchSettings() async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }

    final response = await AppServices.instance.apiClient.get('/settings');
    final data = response.dataMap;
    final companyName = data['company_name']?.toString() ?? '';
    return SystemSettingsEntity(
      companyName: companyName.isEmpty ? 'CV Arthamas Graha' : companyName,
      address: data['address']?.toString() ?? '',
      phone: data['phone']?.toString() ?? '',
      email: data['email']?.toString() ?? '',
      siteSurveyPhotoRequired: data['site_survey_photo_required'] == true,
      canEditSettings: data['can_edit_settings'] == true,
    );
  }

  @override
  Future<String> saveSettings(SystemSettingsEntity settings) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }

    final response = await AppServices.instance.apiClient.put(
      '/settings',
      body: {
        'company_name': settings.companyName,
        'address': settings.address,
        'phone': settings.phone,
        'email': settings.email,
        'site_survey_photo_required': settings.siteSurveyPhotoRequired,
      },
    );
    return response.message;
  }
}
