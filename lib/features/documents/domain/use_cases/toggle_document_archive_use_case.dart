import '../entities/document_entity.dart';
import '../repositories/documents_repository_contract.dart';

class ToggleDocumentArchiveUseCase {
  final DocumentsRepositoryContract _repository;

  const ToggleDocumentArchiveUseCase(this._repository);

  Future<String> call(DocumentEntity document) {
    return _repository.toggleArchive(document);
  }
}
