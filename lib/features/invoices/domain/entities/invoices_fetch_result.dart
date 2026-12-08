import 'company_document_entity.dart';

class InvoicesFetchResult {
  final List<CompanyDocumentEntity> items;
  final CompanyDocumentStats stats;
  final Map<String, String> catalogLabels;
  final Map<String, String> nextNumbers;
  final bool fromCache;

  const InvoicesFetchResult({
    required this.items,
    this.stats = const CompanyDocumentStats(),
    this.catalogLabels = const {},
    this.nextNumbers = const {},
    this.fromCache = false,
  });
}
