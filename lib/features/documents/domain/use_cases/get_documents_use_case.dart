import '../entities/document_entity.dart';
import '../repositories/documents_repository_contract.dart';

class GetDocumentsUseCase {
  final DocumentsRepositoryContract _repository;

  const GetDocumentsUseCase(this._repository);

  Future<({List<DocumentEntity> documents, bool fromCache})> call({
    required String tab,
    required String category,
    required String search,
  }) {
    return _repository.fetchDocuments(
      tab: tab,
      category: category,
      search: search,
    );
  }
}
