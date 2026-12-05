import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

import 'package:medimate_app/features/auth/data/services/auth_api_service.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/home/presentation/screens/home_screen.dart';

class MockAuthService extends Mock implements FirebaseAuthService {}

class MockAuthApiService extends Mock implements AuthApiService {}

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

  testWidgets('backend verification button calls authenticated API', (
    tester,
  ) async {
    final authService = MockAuthService();
    final apiService = MockAuthApiService();

    when(() => apiService.getMe()).thenAnswer(
      (_) async => const AuthenticatedUser(
        uid: 'test-uid',
        email: 'verified@example.com',
        emailVerified: true,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(authService: authService, authApiService: apiService),
      ),
    );

    await tester.ensureVisible(find.text('Verify Backend Connection'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Verify Backend Connection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verify Backend Connection'));

    await tester.pumpAndSettle();

    verify(() => apiService.getMe()).called(1);

    expect(
      find.text('Backend authentication verified successfully'),
      findsOneWidget,
    );
  });

  testWidgets('sync profile button calls authenticated sync API', (
    tester,
  ) async {
    final authService = MockAuthService();
    final apiService = MockAuthApiService();

    when(() => apiService.syncMe())
        .thenAnswer((_) async => 'database-user-123');

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(authService: authService, authApiService: apiService),
      ),
    );

    await tester.ensureVisible(find.text('Sync My Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sync My Profile'));
    await tester.pumpAndSettle();

    verify(() => apiService.syncMe()).called(1);

    expect(
      find.text('PostgreSQL profile synchronized successfully'),
      findsOneWidget,
    );
  });
}
