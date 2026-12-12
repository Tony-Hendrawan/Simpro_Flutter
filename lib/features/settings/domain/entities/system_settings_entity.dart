import 'package:equatable/equatable.dart';

import '../../../../core/network/api_client.dart';

class SystemSettingsEntity extends Equatable {
  final String appName;
  final String? appLogoUrl;
  final bool hasCustomLogo;
  final String companyName;
  final String address;
  final String phone;
  final String email;
  final bool siteSurveyPhotoRequired;
  final bool canEditSettings;
  final ApiFile? logoFile;
  final bool removeLogo;

  const SystemSettingsEntity({
    this.appName = 'SIMPRO',
    this.appLogoUrl,
    this.hasCustomLogo = false,
    this.companyName = 'CV Arthamas Graha',
    this.address = '',
    this.phone = '',
    this.email = '',
    this.siteSurveyPhotoRequired = false,
    this.canEditSettings = false,
    this.logoFile,
    this.removeLogo = false,
  });

  @override
  List<Object?> get props => [
    appName,
    appLogoUrl,
    hasCustomLogo,
    companyName,
    address,
    phone,
    email,
    siteSurveyPhotoRequired,
    canEditSettings,
    logoFile,
    removeLogo,
  ];
}
