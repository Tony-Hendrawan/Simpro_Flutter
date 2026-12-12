import 'progress_report_entity.dart';

class ProgressFetchResult {
  final List<ProgressReportEntity> reports;
  final bool fromCache;

  const ProgressFetchResult({required this.reports, this.fromCache = false});
}
