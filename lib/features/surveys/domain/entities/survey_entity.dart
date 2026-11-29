class SurveyDocumentItem {
  final String fileName;
  final String fileType;
  final String fileUrl;

  const SurveyDocumentItem({
    required this.fileName,
    required this.fileType,
    required this.fileUrl,
  });

  factory SurveyDocumentItem.fromJson(Map<String, dynamic> json) {
    return SurveyDocumentItem(
      fileName: json['file_name']?.toString() ?? 'lampiran',
      fileType: json['file_type']?.toString() ?? 'document',
      fileUrl: json['file_url']?.toString() ?? '',
    );
  }
}

class SurveyEntity {
  final int id;
  final int? userId;
  final int? projectId;
  final String projectCode;
  final String projectName;
  final String projectLocation;
  final String surveyorName;
  final String surveyDate;
  final String landCondition;
  final String status; // 'draft', 'pending', 'review', 'approved', 'rejected'
  final String notes;
  final double? areaSize;
  final double? elevation;
  final String? soilType;
  final String? contour;
  final String? accessibility;
  final List<SurveyDocumentItem> documents;

  const SurveyEntity({
    required this.id,
    this.userId,
    this.projectId,
    this.projectCode = '',
    required this.projectName,
    this.projectLocation = '',
    required this.surveyorName,
    required this.surveyDate,
    required this.landCondition,
    required this.status,
    required this.notes,
    this.areaSize,
    this.elevation,
    this.soilType,
    this.contour,
    this.accessibility,
    this.documents = const [],
  });
}
