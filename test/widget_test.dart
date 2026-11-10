import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/app.dart';
import 'package:medimate_app/core/routing/app_router.dart';
import 'package:medimate_app/core/routing/app_routes.dart';

void main() {
  setUp(() {
    AppRouter.router.go(AppRoutes.splash);
  });

  testWidgets('MediMate splash screen displays correctly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MediMateApp());
    await tester.pumpAndSettle();

    expect(find.text('MediMate'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.byIcon(Icons.medication_outlined), findsOneWidget);
  });

  testWidgets('Splash to login to home navigation works', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MediMateApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);

    await tester.tap(find.text('Continue to Demo Home'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to MediMate'), findsOneWidget);
  });
}
