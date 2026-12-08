import 'dart:typed_data';

import '../entities/document_entity.dart';

abstract interface class DocumentsRepositoryContract {
  Future<({List<DocumentEntity> documents, bool fromCache})> fetchDocuments({
    required String tab,
    required String category,
    required String search,
  });

  Future<String> toggleArchive(DocumentEntity document);

  Future<String> deleteDocument(int id);

  Future<void> uploadDocument({
    required Map<String, dynamic> fields,
    String? path,
    Uint8List? bytes,
    String? filename,
  });
}
