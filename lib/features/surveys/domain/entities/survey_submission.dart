import 'survey_attachment.dart';

class SurveySubmission {
  final String label;
  final int? projectId;
  final String? newProjectName;
  final double? areaSize;
  final double? elevation;
  final String? soilType;
  final String? contour;
  final String? accessibility;
  final String? submitType;
  final List<SurveyAttachment> attachments;

  const SurveySubmission({
    required this.label,
    this.projectId,
    this.newProjectName,
    this.areaSize,
    this.elevation,
    this.soilType,
    this.contour,
    this.accessibility,
    this.submitType,
    this.attachments = const [],
  });
}
