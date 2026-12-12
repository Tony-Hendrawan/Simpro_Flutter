import 'dart:async';

import '../../../../core/di/app_services.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/sync/outbox_service.dart';
import '../../domain/entities/system_settings_entity.dart';
import '../../domain/repositories/system_settings_repository_contract.dart';

class DatabaseBackupStatusData {
  final String schedule;
  final String folderName;
  final String lastRunAt;
  final String lastStatus;
  final String lastFileName;
  final String lastFileUrl;
  final int lastSizeBytes;
  final String lastError;
  final String lastTrigger;

  const DatabaseBackupStatusData({
    this.schedule = 'weekly',
    this.folderName = 'Database-Backup',
    this.lastRunAt = '',
    this.lastStatus = '',
    this.lastFileName = '',
    this.lastFileUrl = '',
    this.lastSizeBytes = 0,
    this.lastError = '',
    this.lastTrigger = '',
  });

  factory DatabaseBackupStatusData.fromMap(Map<String, dynamic> map) {
    return DatabaseBackupStatusData(
      schedule: (map['schedule']?.toString().trim().isNotEmpty == true)
          ? map['schedule'].toString().trim()
          : 'weekly',
      folderName: (map['folder_name']?.toString().trim().isNotEmpty == true)
          ? map['folder_name'].toString().trim()
          : 'Database-Backup',
      lastRunAt: map['last_run_at']?.toString() ?? '',
      lastStatus: map['last_status']?.toString() ?? '',
      lastFileName: map['last_file_name']?.toString() ?? '',
      lastFileUrl: map['last_file_url']?.toString() ?? '',
      lastSizeBytes: (map['last_size_bytes'] as num?)?.toInt() ?? 0,
      lastError: map['last_error']?.toString() ?? '',
      lastTrigger: map['last_trigger']?.toString() ?? '',
    );
  }
}

class SystemSettingsRepository implements SystemSettingsRepositoryContract {
  static const _cacheSettingsKey = 'settings.system';
  static const _cacheBackupKey = 'settings.backup_status';

  @override
  Future<SystemSettingsEntity> fetchSettings() async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }

    final services = AppServices.instance;
    try {
      final response = await services.apiClient.get('/settings');
      final data = response.dataMap;
      await services.db.writeCache(_cacheSettingsKey, data);
      unawaited(services.updateBranding(AppBranding.fromMap(data)));
      return _fromMap(data);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheMap(_cacheSettingsKey);
        if (cached != null) return _fromMap(cached);
      }
      rethrow;
    }
  }

  SystemSettingsEntity _fromMap(Map<String, dynamic> data) {
    final appName = data['app_name']?.toString().trim() ?? '';
    final companyName = data['company_name']?.toString().trim() ?? '';
    final logoUrl = data['app_logo_url']?.toString().trim() ?? '';
    return SystemSettingsEntity(
      appName: appName.isEmpty ? 'SIMPRO' : appName,
      appLogoUrl: logoUrl.isEmpty ? null : logoUrl,
      hasCustomLogo: data['has_custom_logo'] == true,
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

    final services = AppServices.instance;
    final payload = <String, dynamic>{
      'app_name': settings.appName.trim().isEmpty
          ? 'SIMPRO'
          : settings.appName.trim(),
      'company_name': settings.companyName,
      'address': settings.address,
      'phone': settings.phone,
      'email': settings.email,
      'site_survey_photo_required': settings.siteSurveyPhotoRequired,
      if (settings.removeLogo) 'remove_logo': true,
    };

    if (settings.logoFile != null) {
      final response = await services.apiClient.request(
        'POST',
        '/settings',
        body: payload,
        files: [settings.logoFile!],
      );
      if (response.dataMap.isNotEmpty) {
        await services.db.writeCache(_cacheSettingsKey, {
          ...response.dataMap,
          'can_edit_settings': settings.canEditSettings,
        });
        await services.updateBranding(AppBranding.fromMap(response.dataMap));
      }
      return response.message;
    }

    final outcome = await services.outbox.submitOrQueue(
      kind: 'settings.update',
      label: 'Info Perusahaan (${settings.companyName})',
      method: 'POST',
      path: '/settings',
      payload: payload,
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    if (outcome.status == EnqueueStatus.queuedOffline) {
      await services.updateBranding(
        AppBranding(
          appName: payload['app_name'].toString(),
          appLogoUrl: settings.removeLogo ? null : settings.appLogoUrl,
          hasCustomLogo: !settings.removeLogo && settings.hasCustomLogo,
          companyName: settings.companyName,
        ),
      );
    } else {
      unawaited(services.refreshBranding());
    }
    return outcome.message;
  }

  Future<DatabaseBackupStatusData> fetchBackupStatus() async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    try {
      final res = await services.apiClient.get('/backup/status');
      await services.db.writeCache(_cacheBackupKey, res.dataMap);
      return DatabaseBackupStatusData.fromMap(res.dataMap);
    } on ApiException catch (e) {
      if (e.isRetryable) {
        final cached = await services.db.readCacheMap(_cacheBackupKey);
        if (cached != null) return DatabaseBackupStatusData.fromMap(cached);
      }
      rethrow;
    }
  }

  Future<({String message, DatabaseBackupStatusData? status})>
  saveBackupSchedule(String schedule) async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    final outcome = await services.outbox.submitOrQueue(
      kind: 'backup.schedule.update',
      label: 'Jadwal Backup ($schedule)',
      method: 'POST',
      path: '/backup/schedule',
      payload: {'schedule': schedule},
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    if (outcome.status == EnqueueStatus.syncedImmediately) {
      try {
        final latest = await fetchBackupStatus();
        return (message: outcome.message, status: latest);
      } catch (_) {}
    }
    return (message: outcome.message, status: null);
  }

  Future<({String message, DatabaseBackupStatusData status})>
  triggerBackupDriveNow() async {
    if (!AppServices.isInitialized) {
      throw const ApiException('Layanan aplikasi belum siap.');
    }
    final services = AppServices.instance;
    if (await services.connectivity.checkOnline()) {
      final response = await services.apiClient.post('/backup/drive-now');
      await services.db.writeCache(_cacheBackupKey, response.dataMap);
      return (
        message: response.message,
        status: DatabaseBackupStatusData.fromMap(response.dataMap),
      );
    }
    final outcome = await services.outbox.submitOrQueue(
      kind: 'backup.drive_now',
      entityType: 'backup',
      operation: 'create',
      label: 'Jalankan backup database',
      method: 'POST',
      path: '/backup/drive-now',
    );
    if (outcome.status == EnqueueStatus.rejectedByServer) {
      throw ApiException(outcome.message);
    }
    final cached = await services.db.readCacheMap(_cacheBackupKey);
    return (
      message: outcome.message,
      status: cached == null
          ? const DatabaseBackupStatusData(lastStatus: 'pending')
          : DatabaseBackupStatusData.fromMap({
              ...cached,
              'last_status': 'pending',
            }),
    );
  }
}
