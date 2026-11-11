import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:medimate_app/app.dart';
import 'package:medimate_app/core/routing/app_router.dart';
import 'package:medimate_app/core/routing/app_routes.dart';
import 'package:medimate_app/core/routing/auth_route_notifier.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';

class MockAuthService extends Mock implements FirebaseAuthService {}

class MockUser extends Mock implements User {}

void main() {
  late MockAuthService authService;
  late StreamController<User?> authEvents;
  late AuthRouteNotifier notifier;

  setUp(() {
    authService = MockAuthService();

    authEvents = StreamController<User?>.broadcast(sync: true);

    when(() => authService.currentUser).thenReturn(null);
    when(() => authService.authStateChanges)
        .thenAnswer((_) => authEvents.stream);

    notifier = AuthRouteNotifier(authService);
  });

  tearDown(() async {
    notifier.dispose();
    await authEvents.close();
  });

  testWidgets('signed-out user cannot open home', (tester) async {
    // Firebase initial signed-out state has resolved.
    authEvents.add(null);

    final router = AppRouter.createRouter(authNotifier: notifier);
    addTearDown(router.dispose);

    await tester.pumpWidget(MediMateApp(router: router));
    router.go(AppRoutes.home);
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Welcome to MediMate'), findsNothing);
  });

  testWidgets('unverified user is redirected to verification', (tester) async {
    final user = MockUser();
    when(() => user.emailVerified).thenReturn(false);

    authEvents.add(user);

    final router = AppRouter.createRouter(authNotifier: notifier);
    addTearDown(router.dispose);

    await tester.pumpWidget(MediMateApp(router: router));
    router.go(AppRoutes.home);
    await tester.pumpAndSettle();

    expect(find.text('Check Your Email'), findsOneWidget);
    expect(find.text('Welcome to MediMate'), findsNothing);
  });

  testWidgets('verified user can open home', (tester) async {
    final user = MockUser();
    when(() => user.emailVerified).thenReturn(true);

    authEvents.add(user);

    final router = AppRouter.createRouter(authNotifier: notifier);
    addTearDown(router.dispose);

    await tester.pumpWidget(MediMateApp(router: router));
    router.go(AppRoutes.home);
    await tester.pumpAndSettle();

    expect(find.text('Welcome to MediMate'), findsOneWidget);
  });

  testWidgets('sign-out event redirects home to login', (tester) async {
    final user = MockUser();
    when(() => user.emailVerified).thenReturn(true);

    authEvents.add(user);

    final router = AppRouter.createRouter(authNotifier: notifier);
    addTearDown(router.dispose);

    await tester.pumpWidget(MediMateApp(router: router));
    router.go(AppRoutes.home);
    await tester.pumpAndSettle();

    expect(find.text('Welcome to MediMate'), findsOneWidget);

    authEvents.add(null);
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Welcome to MediMate'), findsNothing);
  });
}
