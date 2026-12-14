import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/features/invoices/domain/entities/company_document_entity.dart';
import 'package:simpro/features/invoices/domain/entities/invoice_project_autofill.dart';
import 'package:simpro/features/invoices/domain/entities/invoices_fetch_result.dart';
import 'package:simpro/features/invoices/domain/repositories/invoices_repository_contract.dart';
import 'package:simpro/features/invoices/domain/use_cases/get_invoices_use_case.dart';
import 'package:simpro/features/invoices/domain/use_cases/manage_invoice_use_case.dart';
import 'package:simpro/features/invoices/domain/use_cases/toggle_invoice_paid_use_case.dart';
import 'package:simpro/features/invoices/presentation/blocs/invoices_bloc.dart';

class _FakeInvoicesRepo implements InvoicesRepositoryContract {
  static const _sampleDoc = CompanyDocumentEntity(
    id: 1,
    documentType: 'invoice',
    typeLabel: 'Invoice',
    documentNumber: 'INV/001',
    issuedDate: '2026-12-01',
    recipientName: 'PT Test',
    totalAmount: 1000000,
    status: 'unpaid',
    statusLabel: 'Belum Lunas',
  );

  InvoicesFetchResult fetchResult = const InvoicesFetchResult(
    items: [_sampleDoc],
    stats: CompanyDocumentStats(totalCount: 1, unpaidCount: 1),
  );
  int? toggledId;
  int? deletedId;

  @override
  Future<InvoicesFetchResult> fetchInvoices({
    String documentType = '',
    String status = '',
    String search = '',
    int? projectId,
  }) async => fetchResult;

  @override
  Future<({CompanyDocumentEntity document, String message})> togglePaid(
    int id,
  ) async {
    toggledId = id;
    return (document: _sampleDoc, message: 'Status pembayaran diperbarui.');
  }

  @override
  Future<String> deleteDocument(int id) async {
    deletedId = id;
    return 'Dokumen dihapus.';
  }

  @override
  Future<String> archiveToProject(int id) async => 'Diarsipkan.';

  @override
  Future<({CompanyDocumentEntity document, String message})> revokeDocument(
    int id, {
    String? reason,
  }) async => (document: _sampleDoc, message: 'Dibatalkan.');

  @override
  Future<CompanyDocumentEntity> fetchDetail(int id) async => _sampleDoc;

  @override
  Future<InvoiceProjectAutofill> fetchProjectAutofill() {
    throw UnimplementedError();
  }

  @override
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
  }) {
    throw UnimplementedError();
  }

  @override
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
  }) {
    throw UnimplementedError();
  }
}

void main() {
  test('InvoicesBloc loads, toggles paid, and deletes via use cases', () async {
    final repo = _FakeInvoicesRepo();
    final bloc = InvoicesBloc(
      getInvoicesUseCase: GetInvoicesUseCase(repo),
      togglePaidUseCase: ToggleInvoicePaidUseCase(repo),
      manageInvoiceUseCase: ManageInvoiceUseCase(repo),
    );
    addTearDown(bloc.close);

    final state = await bloc.load(documentType: '', status: '', search: '');
    expect(state.loading, isFalse);
    expect(state.items.length, 1);
    expect(state.items.first.documentNumber, 'INV/001');

    final msg = await bloc.togglePaid(1);
    expect(msg, 'Status pembayaran diperbarui.');
    expect(repo.toggledId, 1);

    final delMsg = await bloc.deleteDocument(1);
    expect(delMsg, 'Dokumen dihapus.');
    expect(repo.deletedId, 1);
  });
}
