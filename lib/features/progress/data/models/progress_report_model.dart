import '../../../../core/ui/app_formatters.dart';
import '../../domain/entities/progress_report_entity.dart';

class ProgressReportModel extends ProgressReportEntity {
  const ProgressReportModel({
    required super.id,
    super.projectId,
    required super.projectName,
    required super.currentProgress,
    required super.addedProgress,
    required super.reportDate,
    required super.reporter,
    required super.description,
    super.photos,
  });

  factory ProgressReportModel.fromJson(Map<String, dynamic> json) {
    final oldPct = (json['old_pct'] as num?)?.toDouble() ?? 0.0;
    final newPct = (json['new_pct'] as num?)?.toDouble() ?? 0.0;
    final rawPhotos = json['photos'] is List ? json['photos'] as List : const [];
    final notes = json['notes']?.toString();
    final action = json['action']?.toString() ?? '';
    final timeAgo = json['time_ago']?.toString() ?? '';

    return ProgressReportModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      projectId: (json['project_id'] as num?)?.toInt(),
      projectName: json['target']?.toString() ?? 'Proyek',
      currentProgress: newPct,
      addedProgress: newPct > oldPct ? (newPct - oldPct) : 0.0,
      reportDate: timeAgo.isNotEmpty
          ? timeAgo
          : AppFormatters.dateTimeIso(json['created_at']?.toString()),
      reporter: json['user']?.toString() ?? '-',
      description: (notes != null && notes.isNotEmpty) ? notes : action,
      photos: rawPhotos.map((e) => '$e').where((e) => e.isNotEmpty).toList(),
    );
  }
}
