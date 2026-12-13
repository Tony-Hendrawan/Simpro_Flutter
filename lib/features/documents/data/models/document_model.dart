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
    super.externalUrl,
    super.metadata,
    super.customFields,
    super.hasSystemFile,
    super.isPreviewable,
    super.isImage,
    super.previewUrl,
    super.filePath,
    super.isPendingSync,
  });

  factory DocumentModel.fromJson(Map<String, dynamic> json) {
    final project = json['project'] is Map
        ? Map<String, dynamic>.from(json['project'] as Map)
        : null;
    final downloadUrl = json['download_url']?.toString();
    final rawMeta = json['metadata'] is Map
        ? Map<String, dynamic>.from(json['metadata'] as Map)
        : const <String, dynamic>{};
    final metaMap = rawMeta.map((k, v) => MapEntry(k, '${v ?? ''}'));

    final rawCustom = json['custom_fields'] as List? ?? const [];
    final customList = rawCustom
        .whereType<Map>()
        .map(
          (cf) => Map<String, dynamic>.from(
            cf,
          ).map((k, v) => MapEntry(k, '${v ?? ''}')),
        )
        .toList();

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
      externalUrl: json['external_url']?.toString(),
      metadata: metaMap,
      customFields: customList,
      hasSystemFile: json['has_system_file'] is bool
          ? json['has_system_file'] as bool
          : ((downloadUrl ?? '').trim().isNotEmpty),
      isPreviewable: json['is_previewable'] == true,
      isImage: json['is_image'] == true,
      previewUrl: json['preview_url']?.toString(),
      filePath: downloadUrl,
    );
  }
}
