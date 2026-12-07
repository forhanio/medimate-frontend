import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/education/medicine_video_screen.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() {
  testWidgets('offers an attributed video without loading it on navigation', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MedicineVideoScreen()));
    expect(find.text('U.S. Food and Drug Administration'), findsOneWidget);
    expect(find.text('Load embedded video'), findsOneWidget);
    expect(find.byType(WebViewWidget), findsNothing);
  });

  testWidgets(
    'keeps the external link and allows retry when WebView is unavailable',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: MedicineVideoScreen()));
      await tester.tap(find.text('Load embedded video'));
      await tester.pumpAndSettle();

      expect(find.text('The embedded player is unavailable.'), findsOneWidget);
      expect(find.text('Retry embedded video'), findsOneWidget);
      expect(find.text('Open on YouTube'), findsOneWidget);
    },
  );
}
