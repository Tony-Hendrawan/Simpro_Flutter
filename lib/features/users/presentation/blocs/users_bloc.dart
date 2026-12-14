import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/users_fetch_result.dart';
import '../../domain/use_cases/get_roles_use_case.dart';
import '../../domain/use_cases/get_users_use_case.dart';

part 'users_event.dart';
part 'users_state.dart';

class UsersBloc extends Bloc<UsersEvent, UsersState> {
  final GetUsersUseCase getUsersUseCase;
  final GetRolesUseCase getRolesUseCase;
  int _loadSequence = 0;

  UsersBloc({required this.getUsersUseCase, required this.getRolesUseCase})
    : super(const UsersState()) {
    on<UsersLoadRequested>(_onLoadRequested);
  }

  Future<UsersState> load({
    required bool isOwner,
    required String search,
  }) async {
    final completer = Completer<void>();
    add(
      UsersLoadRequested(
        isOwner: isOwner,
        search: search,
        completer: completer,
      ),
    );
    await completer.future;
    return state;
  }

  Future<void> _onLoadRequested(
    UsersLoadRequested event,
    Emitter<UsersState> emit,
  ) async {
    final sequence = ++_loadSequence;
    emit(
      UsersState(
        usersResult: state.usersResult,
        roles: state.roles,
        allPermissions: state.allPermissions,
        loading: true,
      ),
    );

    UsersFetchResult? userResult;
    Map<String, dynamic>? rolesData;
    String? userError;
    String? roleError;
    try {
      userResult = await getUsersUseCase(search: event.search);
    } catch (error) {
      userError = error.toString();
    }
    if (event.isOwner) {
      try {
        rolesData = await getRolesUseCase();
      } catch (error) {
        roleError = error.toString();
      }
    }
    if (sequence == _loadSequence) {
      final roles = (rolesData?['roles'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      final permissions = (rolesData?['all_permissions'] as List? ?? const [])
          .map((value) => '$value')
          .toList();
      emit(
        UsersState(
          usersResult: userResult ?? state.usersResult,
          roles: rolesData == null ? state.roles : roles,
          allPermissions: rolesData == null
              ? state.allPermissions
              : permissions,
          loading: false,
          error: userError,
          rolesError: roleError,
        ),
      );
    }
    event.completer?.complete();
  }
}
