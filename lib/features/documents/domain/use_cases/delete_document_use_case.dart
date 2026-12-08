import '../repositories/documents_repository_contract.dart';

class DeleteDocumentUseCase {
  final DocumentsRepositoryContract _repository;

  const DeleteDocumentUseCase(this._repository);

  Future<String> call(int id) => _repository.deleteDocument(id);
}
