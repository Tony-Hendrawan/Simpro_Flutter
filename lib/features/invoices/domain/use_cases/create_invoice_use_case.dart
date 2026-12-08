import '../entities/company_document_entity.dart';
import '../repositories/invoices_repository_contract.dart';

class CreateInvoiceUseCase {
  final InvoicesRepositoryContract _repository;

  const CreateInvoiceUseCase(this._repository);

  Future<CompanyDocumentEntity> call({
    required String documentType,
    int? projectId,
    String? documentNumber,
    String? subject,
    required String issuedDate,
    String? dueDate,
    required String recipientName,
    String? recipientAddress,
    required List<CompanyDocumentItemEntity> items,
    double taxAmount = 0,
    String status = 'unpaid',
    String? notes,
  }) {
    return _repository.createDocument(
      documentType: documentType,
      projectId: projectId,
      documentNumber: documentNumber,
      subject: subject,
      issuedDate: issuedDate,
      dueDate: dueDate,
      recipientName: recipientName,
      recipientAddress: recipientAddress,
      items: items,
      taxAmount: taxAmount,
      status: status,
      notes: notes,
    );
  }
}
