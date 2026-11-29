class ProgressReportEntity {
  final int id;
  final int? projectId;
  final String projectName;
  final double currentProgress;
  final double addedProgress;
  final String reportDate;
  final String reporter;
  final String description;
  final List<String> photos;

  const ProgressReportEntity({
    required this.id,
    this.projectId,
    required this.projectName,
    required this.currentProgress,
    required this.addedProgress,
    required this.reportDate,
    required this.reporter,
    required this.description,
    this.photos = const [],
  });
}
