part of 'documents_bloc.dart';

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
