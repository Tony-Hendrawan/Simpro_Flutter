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
}
