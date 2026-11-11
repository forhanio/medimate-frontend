import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/home/presentation/screens/home_screen.dart';

class MockAuthService extends Mock implements FirebaseAuthService {}

void main() {
  testWidgets('logout button signs out and navigates to login', (tester) async {
    final authService = MockAuthService();

    when(() => authService.logout()).thenAnswer((_) async {});

    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, state) => HomeScreen(authService: authService),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) =>
              const Scaffold(body: Text('Login Screen')),
        ),
      ],
    );

    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    await tester.pumpAndSettle();

    expect(find.byTooltip('Sign Out'), findsOneWidget);

    await tester.tap(find.byTooltip('Sign Out'));

    await tester.pumpAndSettle();

    verify(() => authService.logout()).called(1);

    expect(find.text('Login Screen'), findsOneWidget);
  });
}
