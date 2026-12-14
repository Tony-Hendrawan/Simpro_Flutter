part of 'invoices_bloc.dart';

class InvoicesState {
  final InvoicesFetchResult? result;
  final bool loading;
  final String? error;

  const InvoicesState({this.result, this.loading = true, this.error});

  List<CompanyDocumentEntity> get items => result?.items ?? const [];

  CompanyDocumentStats get stats =>
      result?.stats ?? const CompanyDocumentStats();

  Map<String, String> get catalog =>
      (result?.catalogLabels.isNotEmpty ?? false)
          ? result!.catalogLabels
          : InvoicesRepository.defaultTypeLabels;

  Map<String, String> get nextNumbers => result?.nextNumbers ?? const {};

  bool get fromCache => result?.fromCache ?? false;
}
