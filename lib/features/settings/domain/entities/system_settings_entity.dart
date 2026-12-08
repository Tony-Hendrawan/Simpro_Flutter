import 'package:equatable/equatable.dart';

class SystemSettingsEntity extends Equatable {
  final String companyName;
  final String address;
  final String phone;
  final String email;
  final bool siteSurveyPhotoRequired;
  final bool canEditSettings;

  const SystemSettingsEntity({
    this.companyName = 'CV Arthamas Graha',
    this.address = '',
    this.phone = '',
    this.email = '',
    this.siteSurveyPhotoRequired = false,
    this.canEditSettings = false,
  });

  @override
  List<Object?> get props => [
    companyName,
    address,
    phone,
    email,
    siteSurveyPhotoRequired,
    canEditSettings,
  ];
}
