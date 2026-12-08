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
}
