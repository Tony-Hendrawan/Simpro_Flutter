import '../../domain/entities/project_entity.dart';

class ProjectModel extends ProjectEntity {
  const ProjectModel({
    required super.id,
    required super.code,
    required super.name,
    required super.location,
    super.clientId,
    required super.clientName,
    super.contractValue,
    super.budget,
    super.spent,
    super.remainingBudget,
    required super.progress,
    required super.status,
    super.statusLabel,
    required super.manager,
    super.startDate,
    super.endDate,
    super.isPendingSync,
    super.localCreatedAt,
  });

  factory ProjectModel.fromJson(Map<String, dynamic> json) {
    final client = json['client'] is Map
        ? Map<String, dynamic>.from(json['client'] as Map)
        : null;

    return ProjectModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: json['project_code']?.toString() ?? json['code']?.toString() ?? '-',
      name: json['name']?.toString() ?? '-',
      location: json['location']?.toString() ?? '-',
      clientId:
          (client?['id'] as num?)?.toInt() ??
          (json['client_id'] as num?)?.toInt(),
      clientName:
          client?['name']?.toString() ??
          client?['company']?.toString() ??
          json['client_name']?.toString() ??
          '-',
      contractValue: (json['contract_value'] as num?)?.toDouble(),
      budget: (json['budget'] as num?)?.toDouble(),
      spent: (json['spent'] as num?)?.toDouble(),
      remainingBudget: (json['remaining_budget'] as num?)?.toDouble(),
      progress: (json['progress'] as num?)?.toDouble() ?? 0,
      status: json['status']?.toString() ?? 'aktif',
      statusLabel: json['status_label']?.toString() ?? '',
      manager: json['manager']?.toString() ?? '-',
      startDate: json['start_date']?.toString(),
      endDate: json['end_date']?.toString(),
      isPendingSync: json['is_pending_sync'] == true,
      localCreatedAt: DateTime.tryParse(
        json['local_created_at']?.toString() ?? '',
      ),
    );
  }
}
