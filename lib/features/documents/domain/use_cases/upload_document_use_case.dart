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
    void Function(int sent, int total)? onProgress,
  }) {
    return _repository.uploadDocument(
      fields: fields,
      path: path,
      bytes: bytes,
      filename: filename,
      onProgress: onProgress,
    );
  }

  Future<void> update(
    int id, {
    required Map<String, dynamic> fields,
    String? path,
    Uint8List? bytes,
    String? filename,
    void Function(int sent, int total)? onProgress,
  }) {
    return _repository.updateDocument(
      id,
      fields: fields,
      path: path,
      bytes: bytes,
      filename: filename,
      onProgress: onProgress,
    );
  }
}
