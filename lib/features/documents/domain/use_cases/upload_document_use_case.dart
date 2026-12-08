import 'dart:typed_data';

import '../repositories/documents_repository_contract.dart';

class UploadDocumentUseCase {
  final DocumentsRepositoryContract _repository;

  const UploadDocumentUseCase(this._repository);

  Future<void> call({
    required Map<String, dynamic> fields,
    String? path,
    Uint8List? bytes,
    String? filename,
  }) {
    return _repository.uploadDocument(
      fields: fields,
      path: path,
      bytes: bytes,
      filename: filename,
    );
  }
}
