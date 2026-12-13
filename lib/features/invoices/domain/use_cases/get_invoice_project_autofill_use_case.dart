import '../entities/invoice_project_autofill.dart';
import '../repositories/invoices_repository_contract.dart';

class GetInvoiceProjectAutofillUseCase {
  final InvoicesRepositoryContract _repository;

  const GetInvoiceProjectAutofillUseCase(this._repository);

  Future<InvoiceProjectAutofill> call() {
    return _repository.fetchProjectAutofill();
  }
}
