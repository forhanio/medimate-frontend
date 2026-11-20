import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/prescription/presentation/screens/prescription_document_viewer_screen.dart';

void main() {
  // Synthetic 1x1 PNG; no patient document data.
  final imageBytes = Uint8List.fromList(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aRZkAAAAASUVORK5CYII=',
    ),
  );

  Widget screen(String mimeType) => MaterialApp(
    home: PrescriptionDocumentViewerScreen(
      bytes: imageBytes,
      mimeType: mimeType,
    ),
  );

  testWidgets('displays an image in an interactive viewer', (tester) async {
    await tester.pumpWidget(screen('image/png'));
    await tester.pump();

    expect(find.text('Prescription Document'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('prescription-image-viewer')),
      findsOneWidget,
    );
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });

  testWidgets('rejects unsupported document type in UI', (tester) async {
    await tester.pumpWidget(screen('text/html'));

    expect(
      find.text('Unsupported prescription document type.'),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('prescription-image-viewer')),
      findsNothing,
    );
  });
}
