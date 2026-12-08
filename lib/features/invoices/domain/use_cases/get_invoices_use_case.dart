import '../entities/invoices_fetch_result.dart';
import '../repositories/invoices_repository_contract.dart';

class GetInvoicesUseCase {
  final InvoicesRepositoryContract _repository;

  const GetInvoicesUseCase(this._repository);

  Future<InvoicesFetchResult> call({
    String documentType = '',
    String status = '',
    String search = '',
    int? projectId,
  }) {
    return _repository.fetchInvoices(
      documentType: documentType,
      status: status,
      search: search,
      projectId: projectId,
    );
  }
}
