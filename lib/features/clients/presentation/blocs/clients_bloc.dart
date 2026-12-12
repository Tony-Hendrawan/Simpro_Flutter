import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/use_cases/get_clients_use_case.dart';
import 'clients_event.dart';
import 'clients_state.dart';

class ClientsBloc extends Bloc<ClientsEvent, ClientsState> {
  final GetClientsUseCase _getClients;

  ClientsBloc(this._getClients) : super(const ClientsState()) {
    on<ClientsLoadRequested>(_onLoadRequested);
  }

  Future<void> load({required String search, required String category}) async {
    final completed = stream.firstWhere((state) => !state.loading);
    add(ClientsLoadRequested(search: search, category: category));
    await completed;
  }

  Future<void> _onLoadRequested(
    ClientsLoadRequested event,
    Emitter<ClientsState> emit,
  ) async {
    emit(
      ClientsState(
        clients: state.clients,
        categories: state.categories,
        loading: true,
        fromCache: state.fromCache,
      ),
    );
    try {
      final result = await _getClients(
        search: event.search,
        category: event.category,
      );
      emit(
        ClientsState(
          clients: result.clients,
          categories: result.availableCategories,
          loading: false,
          fromCache: result.fromCache,
        ),
      );
    } catch (error) {
      emit(
        ClientsState(
          clients: state.clients,
          categories: state.categories,
          loading: false,
          fromCache: state.fromCache,
          error: error.toString(),
        ),
      );
    }
  }
}
