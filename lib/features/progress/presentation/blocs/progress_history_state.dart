import 'package:equatable/equatable.dart';

import '../../domain/entities/progress_report_entity.dart';

class ProgressHistoryState extends Equatable {
  final List<ProgressReportEntity> reports;
  final bool loading;
  final String? error;

  const ProgressHistoryState({
    this.reports = const [],
    this.loading = true,
    this.error,
  });

  @override
  List<Object?> get props => [reports, loading, error];
}
