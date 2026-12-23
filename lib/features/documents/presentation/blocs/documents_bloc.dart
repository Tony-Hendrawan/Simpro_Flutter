import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/document_entity.dart';
import '../../domain/use_cases/delete_document_use_case.dart';
import '../../domain/use_cases/get_documents_use_case.dart';
import '../../domain/use_cases/toggle_document_archive_use_case.dart';

part 'documents_event.dart';
part 'documents_state.dart';

class DocumentsBloc extends Bloc<DocumentsEvent, DocumentsState> {
  final GetDocumentsUseCase getDocumentsUseCase;
  final ToggleDocumentArchiveUseCase toggleArchiveUseCase;
  final DeleteDocumentUseCase deleteDocumentUseCase;
  int _loadSequence = 0;

  DocumentsBloc({
    required this.getDocumentsUseCase,
    required this.toggleArchiveUseCase,
    required this.deleteDocumentUseCase,
  }) : super(const DocumentsState()) {
    on<DocumentsLoadRequested>(_onLoadRequested);
    on<DocumentsToggleArchiveRequested>(_onToggleArchiveRequested);
    on<DocumentsDeleteRequested>(_onDeleteRequested);
  }

  Future<DocumentsState> load({
    required String tab,
    required String category,
    required String search,
  }) async {
    final completer = Completer<void>();
    add(
      DocumentsLoadRequested(
        tab: tab,
        category: category,
        search: search,
        completer: completer,
      ),
    );
    await completer.future;
    return state;
  }

  Future<String> toggleArchive(DocumentEntity document) {
    final completer = Completer<String>();
    add(DocumentsToggleArchiveRequested(document, completer: completer));
    return completer.future;
  }

  Future<String> delete(int id) {
    final completer = Completer<String>();
    add(DocumentsDeleteRequested(id, completer: completer));
    return completer.future;
  }

  Future<void> _onLoadRequested(
    DocumentsLoadRequested event,
    Emitter<DocumentsState> emit,
  ) async {
    final sequence = ++_loadSequence;
    emit(
      DocumentsState(
        documents: state.documents,
        loading: true,
        fromCache: state.fromCache,
      ),
    );
    try {
      final result = await getDocumentsUseCase(
        tab: event.tab,
        category: event.category,
        search: event.search,
      );
      if (sequence == _loadSequence) {
        emit(
          DocumentsState(
            documents: result.documents,
            loading: false,
            fromCache: result.fromCache,
          ),
        );
      }
    } catch (error) {
      if (sequence == _loadSequence) {
        emit(
          DocumentsState(
            documents: state.documents,
            loading: false,
            fromCache: state.fromCache,
            error: error.toString(),
          ),
        );
      }
    } finally {
      event.completer?.complete();
    }
  }

  Future<void> _onToggleArchiveRequested(
    DocumentsToggleArchiveRequested event,
    Emitter<DocumentsState> emit,
  ) async {
    try {
      final msg = await toggleArchiveUseCase(event.document);
      event.completer?.complete(msg);
    } catch (error, stackTrace) {
      event.completer?.completeError(error, stackTrace);
    }
  }

  Future<void> _onDeleteRequested(
    DocumentsDeleteRequested event,
    Emitter<DocumentsState> emit,
  ) async {
    try {
      final msg = await deleteDocumentUseCase(event.id);
      event.completer?.complete(msg);
    } catch (error, stackTrace) {
      event.completer?.completeError(error, stackTrace);
    }
  }
}
