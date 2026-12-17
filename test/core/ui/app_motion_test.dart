import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/core/ui/app_components.dart';
import 'package:simpro/core/ui/app_motion.dart';

void main() {
  test('AppColors menggunakan navy #000080 dan background putih bersih', () {
    expect(AppColors.primary, const Color(0xFF000080));
    expect(AppColors.background, const Color(0xFFFFFFFF));
    expect(AppColors.surface, Colors.white);
  });

  testWidgets('AppMotion stagger 50ms per item dan versi singkat saat reduce motion', (
    tester,
  ) async {
    late Duration normal0;
    late Duration normal2;
    late Duration normal10;
    late Duration reduced2;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            normal0 = AppMotion.resolveStaggerDelay(context, 0);
            normal2 = AppMotion.resolveStaggerDelay(context, 2);
            normal10 = AppMotion.resolveStaggerDelay(context, 10);
            return MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: Builder(
                builder: (reducedCtx) {
                  reduced2 = AppMotion.resolveStaggerDelay(reducedCtx, 2);
                  return const SizedBox.shrink();
                },
              ),
            );
          },
        ),
      ),
    );

    expect(normal0, Duration.zero);
    expect(normal2, const Duration(milliseconds: 100));
    expect(normal10, const Duration(milliseconds: 350));
    expect(reduced2, const Duration(milliseconds: 20));
  });

  testWidgets('SpringPressButton merespons tap dan StaggeredEntrance tampil rapi', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StaggeredEntrance(
            index: 1,
            child: SpringPressButton(
              onTap: () => tapped = true,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Tombol Uji'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tombol Uji'));
    await tester.pumpAndSettle();
    expect(tapped, isTrue);
  });

  testWidgets('showOriginPopup muncul 250ms dari tombol asal', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (btnContext) => ElevatedButton(
                onPressed: () {
                  showOriginPopup<void>(
                    anchorContext: btnContext,
                    width: 240,
                    builder: (_) => const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Popup Dari Origin'),
                    ),
                  );
                },
                child: const Text('Buka Popup'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka Popup'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();

    expect(find.text('Popup Dari Origin'), findsOneWidget);
  });
}
