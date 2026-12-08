import '../entities/company_document_entity.dart';
import '../repositories/invoices_repository_contract.dart';

class ManageInvoiceUseCase {
  final InvoicesRepositoryContract _repository;

  const ManageInvoiceUseCase(this._repository);

  Future<String> archive(int id) => _repository.archiveToProject(id);

  Future<({CompanyDocumentEntity document, String message})> revoke(
    int id, {
    String? reason,
  }) {
    return _repository.revokeDocument(id, reason: reason);
  }

  Future<String> delete(int id) => _repository.deleteDocument(id);

  Future<CompanyDocumentEntity> detail(int id) => _repository.fetchDetail(id);
}
