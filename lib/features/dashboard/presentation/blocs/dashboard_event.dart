import 'package:equatable/equatable.dart';

abstract class DashboardEvent extends Equatable {
  const DashboardEvent();

  @override
  List<Object?> get props => [];
}

class DashboardLoadRequested extends DashboardEvent {
  const DashboardLoadRequested();
}

/// Sinkronisasi ulang data API secara diam-diam di background tanpa indikator loading UI.
class DashboardSilentRefreshRequested extends DashboardEvent {
  const DashboardSilentRefreshRequested();
}