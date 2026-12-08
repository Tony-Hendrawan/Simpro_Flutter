import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simpro/core/ui/pdf_preview_page.dart';

void main() {
  testWidgets('PdfPreviewPage renders header and graceful fallback when file is missing', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PdfPreviewPage(
          title: 'Invoice INV-2026-001',
          filePath: '/nonexistent/simpro_demo_missing.pdf',
          savedLocationHint: '/nonexistent/simpro_demo_missing.pdf',
        ),
      ),
    );

    expect(find.text('Invoice INV-2026-001'), findsOneWidget);
    expect(find.text('Berkas PDF belum ditemukan di perangkat.'), findsOneWidget);
    expect(find.byIcon(Icons.zoom_in_rounded), findsNothing);
  });

  testWidgets('ViewDocumentButton displays Lihat label with eye icon', (
    WidgetTester tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ViewDocumentButton(onPressed: () => tapped = true),
        ),
      ),
    );

    expect(find.text('Lihat'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    await tester.tap(find.text('Lihat'));
    expect(tapped, isTrue);
  });
}
