import '../../domain/entities/client_entity.dart';

class ClientModel extends ClientEntity {
  const ClientModel({
    required super.id,
    required super.name,
    required super.email,
    required super.phone,
    required super.address,
    required super.category,
    super.company,
    super.projectsCount,
    super.notes,
    super.isPendingSync,
  });

  factory ClientModel.fromJson(Map<String, dynamic> json) {
    return ClientModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      category: json['category']?.toString() ?? 'Klien',
      company: json['company']?.toString() ?? '',
      projectsCount: (json['projects_count'] as num?)?.toInt() ?? 0,
      notes: json['notes']?.toString() ?? '',
      isPendingSync: json['is_pending_sync'] == true,
    );
  }
}
