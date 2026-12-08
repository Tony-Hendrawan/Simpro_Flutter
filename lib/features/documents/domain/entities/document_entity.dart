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
  final bool hasSystemFile;
  final String? filePath;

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
    this.hasSystemFile = true,
    this.filePath,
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
    hasSystemFile,
    filePath,
  ];
}
