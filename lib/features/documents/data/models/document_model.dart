import '../../domain/entities/document_entity.dart';

class DocumentModel extends DocumentEntity {
  const DocumentModel({
    required super.id,
    required super.name,
    required super.category,
    required super.projectName,
    super.projectId,
    required super.size,
    required super.uploadedBy,
    super.isArchived,
    super.createdAt,
    super.googleDriveUrl,
    super.hasSystemFile,
    super.filePath,
  });

  factory DocumentModel.fromJson(Map<String, dynamic> json) {
    final project = json['project'] is Map
        ? Map<String, dynamic>.from(json['project'] as Map)
        : null;
    final downloadUrl = json['download_url']?.toString();
    return DocumentModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '-',
      category: json['category']?.toString() ?? 'lainnya',
      projectName: project?['name']?.toString() ?? '-',
      projectId: (json['project_id'] as num?)?.toInt(),
      size: json['size']?.toString() ?? '-',
      uploadedBy: json['uploaded_by']?.toString() ?? '-',
      isArchived: json['is_archived'] == true,
      createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
      googleDriveUrl: json['google_drive_url']?.toString(),
      hasSystemFile: json['has_system_file'] is bool
          ? json['has_system_file'] as bool
          : ((downloadUrl ?? '').trim().isNotEmpty),
      filePath: downloadUrl,
    );
  }
}
