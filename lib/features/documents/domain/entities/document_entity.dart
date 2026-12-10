import 'package:equatable/equatable.dart';

class DocumentEntity extends Equatable {
  final int id;
  final String name;
  final String
  category; // 'kontrak', 'gambar_kerja', 'rab', 'laporan', 'legal', 'lainnya'
  final String projectName;
  final int? projectId;
  final String size;
  final String uploadedBy;
  final bool isArchived;
  final DateTime? createdAt;
  final String? googleDriveUrl;
  final String? externalUrl;
  final Map<String, String> metadata;
  final List<Map<String, String>> customFields;
  final bool hasSystemFile;
  final bool isPreviewable;
  final bool isImage;
  final String? previewUrl;
  final String? filePath;
  final bool isPendingSync;

  const DocumentEntity({
    required this.id,
    required this.name,
    required this.category,
    required this.projectName,
    this.projectId,
    required this.size,
    required this.uploadedBy,
    this.isArchived = false,
    this.createdAt,
    this.googleDriveUrl,
    this.externalUrl,
    this.metadata = const {},
    this.customFields = const [],
    this.hasSystemFile = true,
    this.isPreviewable = false,
    this.isImage = false,
    this.previewUrl,
    this.filePath,
    this.isPendingSync = false,
  });

  @override
  List<Object?> get props => [
    id,
    name,
    category,
    projectName,
    projectId,
    size,
    uploadedBy,
    isArchived,
    createdAt,
    googleDriveUrl,
    externalUrl,
    metadata,
    customFields,
    hasSystemFile,
    isPreviewable,
    isImage,
    previewUrl,
    filePath,
    isPendingSync,
  ];
}
