import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/use_cases/get_dashboard_use_case.dart';
import 'dashboard_event.dart';
import 'dashboard_state.dart';

class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  final GetDashboardUseCase getDashboardUseCase;

  DashboardBloc({
    required this.getDashboardUseCase,
  }) : super(const DashboardInitial()) {
    on<DashboardLoadRequested>(_onLoadRequested);
    on<DashboardSilentRefreshRequested>(_onSilentRefreshRequested);
  }

  Future<void> _onLoadRequested(
    DashboardLoadRequested event,
    Emitter<DashboardState> emit,
  ) async {
    final current = state;
    if (current is DashboardSuccess) {
      emit(DashboardSuccess(current.summary, isRefreshing: true));
    } else {
      final cached = await getDashboardUseCase.readCached();
      if (cached != null) {
        emit(
          DashboardSuccess(
            cached.copyWithCacheState(
              isFromCache: true,
              cacheReason: 'Memeriksa pembaruan data dari server API...',
            ),
            isRefreshing: true,
          ),
        );
      } else {
        emit(const DashboardLoading());
      }
    }

    final result = await getDashboardUseCase();
    result.fold(
      (failure) => emit(DashboardFailure(failure)),
      (summary) => emit(DashboardSuccess(summary, isRefreshing: false)),
    );
  }

  Future<void> _onSilentRefreshRequested(
    DashboardSilentRefreshRequested event,
    Emitter<DashboardState> emit,
  ) async {
    final result = await getDashboardUseCase();
    result.fold(
      (_) {
        // Pertahankan data yang sudah tampil apabila sinkronisasi background gagal.
      },
      (summary) => emit(DashboardSuccess(summary, isRefreshing: false)),
    );
  }
}