import 'package:equatable/equatable.dart';
import '../../domain/entities/dashboard_summary.dart';

abstract class DashboardState extends Equatable {
  const DashboardState();

  @override
  List<Object?> get props => [];
}

class DashboardInitial extends DashboardState {
  const DashboardInitial();
}

class DashboardLoading extends DashboardState {
  const DashboardLoading();
}

class DashboardSuccess extends DashboardState {
  final DashboardSummary summary;
  final bool isRefreshing;

  const DashboardSuccess(
    this.summary, {
    this.isRefreshing = false,
  });

  @override
  List<Object?> get props => [summary, isRefreshing];
}

class DashboardFailure extends DashboardState {
  final String message;

  const DashboardFailure(this.message);

  @override
  List<Object?> get props => [message];
}