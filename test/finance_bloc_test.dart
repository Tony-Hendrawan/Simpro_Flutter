import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/features/finance/domain/entities/finance_dashboard_entity.dart';
import 'package:simpro/features/finance/domain/repositories/finance_repository_contract.dart';
import 'package:simpro/features/finance/domain/use_cases/get_finance_dashboard_use_case.dart';
import 'package:simpro/features/finance/domain/use_cases/update_finance_extra_data_use_case.dart';
import 'package:simpro/features/finance/domain/use_cases/void_finance_transaction_use_case.dart';
import 'package:simpro/features/finance/presentation/blocs/finance_bloc.dart';

class _FakeFinanceRepo implements FinanceRepositoryContract {
  int? voidedId;
  int? updatedExtraId;

  @override
  Future<FinanceDashboardEntity> fetchFinance({
    String type = '',
    String search = '',
    int? projectId,
    String periodMode = 'monthly',
    int? month,
    int? year,
    String? dateFrom,
    String? dateTo,
    String? category,
    bool includeVoided = true,
  }) async {
    return const FinanceDashboardEntity(
      totalBudget: 100000000,
      totalIncome: 50000000,
      totalExpense: 25000000,
    );
  }

  @override
  Future<String> voidTransaction(int id, String reason) async {
    voidedId = id;
    return 'Transaksi divoid.';
  }

  @override
  Future<String> updateTransaction(
    int id, {
    required int projectId,
    required String type,
    required String category,
    required double amount,
    required String date,
    required String description,
  }) async => 'Transaksi diperbarui.';

  @override
  Future<String> deleteTransaction(int id) async => 'Transaksi dihapus.';

  @override
  Future<({int id, String documentNumber, String documentType, String pdfPath})>
  generateDocumentFromTransaction(
    int id, {
    required String documentType,
  }) async => (
    id: 1,
    documentNumber: 'DOC-001',
    documentType: documentType,
    pdfPath: '/invoices/1/pdf',
  );

  @override
  Future<String> updateExtraData(
    int id, {
    required String fieldKey,
    required String fieldValue,
  }) async {
    updatedExtraId = id;
    return 'Data tambahan diperbarui.';
  }

  @override
  Future<List<Map<String, dynamic>>> fetchCategories() async => const [];

  @override
  Future<List<Map<String, dynamic>>> fetchInvoices() async => const [];

  @override
  Future<String> storeTransaction({
    required int projectId,
    int? financeCategoryId,
    String? customCategoryName,
    required String type,
    required double amount,
    required String date,
    required String description,
    Map<String, dynamic> extraData = const {},
  }) {
    throw UnimplementedError();
  }

  @override
  Future<String> storeTransactionsBatch({
    required int projectId,
    required List<Map<String, dynamic>> items,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<String> createCategory({required String name, required String type}) {
    throw UnimplementedError();
  }

  @override
  Future<String> updateCategory(
    int id, {
    required String name,
    required String type,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<String> toggleCategory(int id) {
    throw UnimplementedError();
  }
}

void main() {
  test('FinanceBloc loads, voids, and updates extra data via use cases', () async {
    final repo = _FakeFinanceRepo();
    final bloc = FinanceBloc(
      getDashboardUseCase: GetFinanceDashboardUseCase(repo),
      voidTransactionUseCase: VoidFinanceTransactionUseCase(repo),
      updateExtraDataUseCase: UpdateFinanceExtraDataUseCase(repo),
    );
    addTearDown(bloc.close);

    final state = await bloc.load(type: 'expense', search: '');
    expect(state.loading, isFalse);
    expect(state.data.totalBudget, 100000000);
    expect(state.data.totalExpense, 25000000);

    final voidMsg = await bloc.voidTransaction(7, 'Salah input');
    expect(voidMsg, 'Transaksi divoid.');
    expect(repo.voidedId, 7);

    final extraMsg = await bloc.updateExtraData(
      7,
      fieldKey: 'no_nota',
      fieldValue: 'N-01',
    );
    expect(extraMsg, 'Data tambahan diperbarui.');
    expect(repo.updatedExtraId, 7);
  });
}
