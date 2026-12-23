import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/features/documents/domain/entities/document_entity.dart';
import 'package:simpro/features/documents/domain/repositories/documents_repository_contract.dart';
import 'package:simpro/features/documents/domain/use_cases/delete_document_use_case.dart';
import 'package:simpro/features/documents/domain/use_cases/get_documents_use_case.dart';
import 'package:simpro/features/documents/domain/use_cases/toggle_document_archive_use_case.dart';
import 'package:simpro/features/documents/presentation/blocs/documents_bloc.dart';

class _FakeDocumentsRepo implements DocumentsRepositoryContract {
  List<DocumentEntity> items = const [
    DocumentEntity(
      id: 1,
      name: 'Kontrak.pdf',
      category: 'kontrak',
      projectId: 1,
      projectName: 'Proyek A',
      size: '120 KB',
      uploadedBy: 'Admin',
      isArchived: false,
    ),
  ];
  int? archivedId;
  int? deletedId;

  @override
  Future<({List<DocumentEntity> documents, bool fromCache})> fetchDocuments({
    required String tab,
    required String category,
    required String search,
  }) async => (documents: items, fromCache: false);

  @override
  Future<String> toggleArchive(DocumentEntity doc) async {
    archivedId = doc.id;
    return 'Dokumen diarsipkan.';
  }

  @override
  Future<String> deleteDocument(int id) async {
    deletedId = id;
    return 'Dokumen dihapus.';
  }

  @override
  Future<void> uploadDocument({
    required Map<String, dynamic> fields,
    String? path,
    Uint8List? bytes,
    String? filename,
    void Function(int sent, int total)? onProgress,
  }) async {}

  @override
  Future<void> updateDocument(
    int id, {
    required Map<String, dynamic> fields,
    String? path,
    Uint8List? bytes,
    String? filename,
    void Function(int sent, int total)? onProgress,
  }) async {}
}

void main() {
  test('DocumentsBloc loads, toggles archive, and deletes via use cases', () async {
    final repo = _FakeDocumentsRepo();
    final bloc = DocumentsBloc(
      getDocumentsUseCase: GetDocumentsUseCase(repo),
      toggleArchiveUseCase: ToggleDocumentArchiveUseCase(repo),
      deleteDocumentUseCase: DeleteDocumentUseCase(repo),
    );
    addTearDown(bloc.close);

    final state = await bloc.load(tab: 'active', category: 'semua', search: '');
    expect(state.loading, isFalse);
    expect(state.documents.length, 1);
    expect(state.documents.first.name, 'Kontrak.pdf');

    final archMsg = await bloc.toggleArchive(state.documents.first);
    expect(archMsg, 'Dokumen diarsipkan.');
    expect(repo.archivedId, 1);

    final delMsg = await bloc.delete(1);
    expect(delMsg, 'Dokumen dihapus.');
    expect(repo.deletedId, 1);
  });
}
