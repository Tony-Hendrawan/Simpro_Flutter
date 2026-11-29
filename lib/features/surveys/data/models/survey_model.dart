import '../../../../core/ui/app_formatters.dart';
import '../../domain/entities/survey_entity.dart';

class SurveyModel extends SurveyEntity {
  const SurveyModel({
    required super.id,
    super.projectId,
    required super.projectName,
    required super.surveyorName,
    required super.surveyDate,
    required super.landCondition,
    required super.status,
    required super.notes,
    super.areaSize,
    super.elevation,
    super.soilType,
    super.contour,
    super.accessibility,
    super.documents,
  });

  factory SurveyModel.fromJson(Map<String, dynamic> json) {
    final project = json['project'] is Map
        ? Map<String, dynamic>.from(json['project'] as Map)
        : null;
    final surveyor = json['surveyor'] is Map
        ? Map<String, dynamic>.from(json['surveyor'] as Map)
        : null;
    final rawDocs = json['documents'] as List? ?? const [];

    final id = (json['id'] as num?)?.toInt() ?? 0;
    final soil = json['soil_type']?.toString();
    final contour = json['contour']?.toString();

    return SurveyModel(
      id: id,
      projectId: (json['project_id'] as num?)?.toInt(),
      projectName: project?['name']?.toString() ?? 'Proyek #${json['project_id'] ?? '-'}',
      surveyorName: surveyor?['name']?.toString() ?? '-',
      surveyDate: AppFormatters.dateShort(json['created_at']?.toString()),
      landCondition: [
        if (soil != null && soil.isNotEmpty) soil,
        if (contour != null && contour.isNotEmpty) contour,
      ].join(' · '),
      status: json['status']?.toString() ?? 'draft',
      notes: json['reviewer_notes']?.toString() ?? '',
      areaSize: (json['area_size'] as num?)?.toDouble(),
      elevation: (json['elevation'] as num?)?.toDouble(),
      soilType: soil,
      contour: contour,
      accessibility: json['accessibility']?.toString(),
      documents: rawDocs
          .whereType<Map>()
          .map((d) => SurveyDocumentItem.fromJson(Map<String, dynamic>.from(d)))
          .toList(),
    );
  }
}
