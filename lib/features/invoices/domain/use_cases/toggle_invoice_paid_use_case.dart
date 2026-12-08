import '../entities/company_document_entity.dart';
import '../repositories/invoices_repository_contract.dart';

class ToggleInvoicePaidUseCase {
  final InvoicesRepositoryContract _repository;

  const ToggleInvoicePaidUseCase(this._repository);

  Future<({CompanyDocumentEntity document, String message})> call(int id) {
    return _repository.togglePaid(id);
  }
}
