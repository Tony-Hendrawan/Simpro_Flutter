import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/document_entity.dart';
import '../../domain/use_cases/delete_document_use_case.dart';
import '../../domain/use_cases/get_documents_use_case.dart';
import '../../domain/use_cases/toggle_document_archive_use_case.dart';

class DocumentsState {
  final List<DocumentEntity> documents;
  final bool loading;
  final bool fromCache;
  final String? error;

  const DocumentsState({
    this.documents = const [],
    this.loading = true,
    this.fromCache = false,
    this.error,
  });
}

class DocumentsBloc extends Cubit<DocumentsState> {
  final GetDocumentsUseCase getDocumentsUseCase;
  final ToggleDocumentArchiveUseCase toggleArchiveUseCase;
  final DeleteDocumentUseCase deleteDocumentUseCase;
  int _loadSequence = 0;

  DocumentsBloc({
    required this.getDocumentsUseCase,
    required this.toggleArchiveUseCase,
    required this.deleteDocumentUseCase,
  }) : super(const DocumentsState());

  Future<DocumentsState> load({
    required String tab,
    required String category,
    required String search,
  }) async {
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
        tab: tab,
        category: category,
        search: search,
      );
      if (sequence != _loadSequence) return state;
      emit(
        DocumentsState(
          documents: result.documents,
          loading: false,
          fromCache: result.fromCache,
        ),
      );
      return state;
    } catch (error) {
      if (sequence != _loadSequence) return state;
      emit(
        DocumentsState(
          documents: state.documents,
          loading: false,
          fromCache: state.fromCache,
          error: error.toString(),
        ),
      );
      return state;
    }
  }

  Future<String> toggleArchive(DocumentEntity document) =>
      toggleArchiveUseCase(document);

  Future<String> delete(int id) => deleteDocumentUseCase(id);
}
