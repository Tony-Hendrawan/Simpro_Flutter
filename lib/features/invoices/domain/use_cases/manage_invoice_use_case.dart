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

  Future<CompanyDocumentEntity> update(
    int id, {
    required String documentType,
    int? projectId,
    int? referenceInvoiceId,
    String? documentNumber,
    String? subject,
    required String issuedDate,
    String? dueDate,
    required String recipientName,
    String? recipientAddress,
    required List<CompanyDocumentItemEntity> items,
    double? receiptAmount,
    double discountPercent = 0,
    double taxPercent = 0,
    double taxAmount = 0,
    String status = 'unpaid',
    String? paymentMethod,
    String? billingCategory,
    String? notes,
    List<CustomFieldEntry> customFields = const [],
    String? signatureFilePath,
    String? legalisirFilePath,
  }) {
    return _repository.updateDocument(
      id,
      documentType: documentType,
      projectId: projectId,
      referenceInvoiceId: referenceInvoiceId,
      documentNumber: documentNumber,
      subject: subject,
      issuedDate: issuedDate,
      dueDate: dueDate,
      recipientName: recipientName,
      recipientAddress: recipientAddress,
      items: items,
      receiptAmount: receiptAmount,
      discountPercent: discountPercent,
      taxPercent: taxPercent,
      taxAmount: taxAmount,
      status: status,
      paymentMethod: paymentMethod,
      billingCategory: billingCategory,
      notes: notes,
      customFields: customFields,
      signatureFilePath: signatureFilePath,
      legalisirFilePath: legalisirFilePath,
    );
  }
}
