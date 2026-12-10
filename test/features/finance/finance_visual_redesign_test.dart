import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/features/finance/data/repositories/finance_repository.dart';
import 'package:simpro/features/finance/presentation/widgets/finance_donut_chart.dart';

void main() {
  test('FinanceDashboardData parses income and expense breakdowns sorted desc', () {
    final parsed = FinanceDashboardData.fromRaw({
      'summary': {
        'total_budget': 10000000,
        'total_spent': 2500000,
        'total_income': 500000,
        'total_expense': 905000,
        'material_delivered_value': 1200000,
        'material_pending_value': 300000,
        'equipment_active_daily_cost': 150000,
        'equipment_borrowed_count': 2,
      },
      'income_category_breakdown': [
        {'category': 'Lainnya', 'total': 150000, 'count': 1, 'percentage': 30.0},
        {'category': 'Gaji', 'total': 350000, 'count': 2, 'percentage': 70.0},
      ],
      'expense_category_breakdown': [
        {'category': 'Transport', 'total': 100000, 'count': 2, 'percentage': 11.0},
        {'category': 'Material', 'total': 805000, 'count': 5, 'percentage': 89.0},
      ],
      'data': const [],
    });

    expect(parsed.remainingBudget, 7500000);
    expect(parsed.utilizationPercent, 25.0);
    expect(parsed.incomeCategoryBreakdown.first.category, 'Gaji');
    expect(parsed.incomeCategoryBreakdown.first.percentage, 70.0);
    expect(parsed.expenseCategoryBreakdown.first.category, 'Material');
    expect(parsed.equipmentBorrowedCount, 2);
  });

  testWidgets('FinanceDonutChart renders legend, tooltip on tap, and privacy mask', (
    tester,
  ) async {
    int? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                FinanceDonutChart(
                  segments: const [
                    FinanceDonutSegment(
                      label: 'Gaji',
                      amount: 350000,
                      count: 2,
                      percentage: 70.0,
                      color: Color(0xFF047857),
                    ),
                    FinanceDonutSegment(
                      label: 'Lainnya',
                      amount: 150000,
                      count: 1,
                      percentage: 30.0,
                      color: Color(0xFF1D4ED8),
                    ),
                  ],
                  hideAmounts: true,
                  selectedIndex: selected,
                  onSelectSegment: (idx) => setState(() => selected = idx),
                ),
                const FinanceCategoryBreakdownRow(
                  category: 'Gaji',
                  amount: 350000,
                  count: 2,
                  percentage: 70.0,
                  color: Color(0xFF047857),
                  hideAmounts: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('70.0%'), findsOneWidget);
    expect(find.text('30.0%'), findsOneWidget);
    expect(find.text('Rp ••••••'), findsOneWidget);
    expect(find.text('2 trx · 70.0%'), findsOneWidget);

    await tester.tap(find.text('70.0%'));
    await tester.pumpAndSettle();
    expect(find.text('Gaji (2 trx · 70.0%)'), findsOneWidget);
  });
}
