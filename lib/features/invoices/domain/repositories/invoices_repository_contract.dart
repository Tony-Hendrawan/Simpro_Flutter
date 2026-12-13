import '../entities/company_document_entity.dart';
import '../entities/invoice_project_autofill.dart';
import '../entities/invoices_fetch_result.dart';

abstract interface class InvoicesRepositoryContract {
  Future<InvoicesFetchResult> fetchInvoices({
    String documentType = '',
    String status = '',
    String search = '',
    int? projectId,
  });

  Future<InvoiceProjectAutofill> fetchProjectAutofill();

  Future<CompanyDocumentEntity> fetchDetail(int id);

  Future<CompanyDocumentEntity> createDocument({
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
  });

  Future<CompanyDocumentEntity> updateDocument(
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
  });

  Future<({CompanyDocumentEntity document, String message})> togglePaid(int id);

  Future<String> archiveToProject(int id);

  Future<({CompanyDocumentEntity document, String message})> revokeDocument(
    int id, {
    String? reason,
  });

  Future<String> deleteDocument(int id);
}
