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

  testWidgets('unverified user is redirected to email verification', (
    tester,
  ) async {
    final user = MockUser();

    when(() => user.emailVerified).thenReturn(false);

    authEvents.add(user);

    final router = AppRouter.createRouter(authNotifier: notifier);

    addTearDown(router.dispose);

    await tester.pumpWidget(MediMateApp(router: router));

    router.go(AppRoutes.home);
    await tester.pumpAndSettle();

    expect(notifier.isReady, isTrue);
    expect(notifier.isSignedIn, isTrue);
    expect(notifier.isEmailVerified, isFalse);

    expect(
      router.routeInformationProvider.value.uri.path,
      AppRoutes.verifyEmail,
    );

    expect(find.text('Check Your Email'), findsOneWidget);
  });

  testWidgets('verified user reaches home after notifier refresh', (
    tester,
  ) async {
    final user = MockUser();

    when(() => user.emailVerified).thenReturn(false);

    authEvents.add(user);

    final router = AppRouter.createRouter(authNotifier: notifier);

    addTearDown(router.dispose);

    await tester.pumpWidget(MediMateApp(router: router));

    router.go(AppRoutes.home);
    await tester.pumpAndSettle();

    expect(find.text('Check Your Email'), findsOneWidget);

    // Simulate Firebase user data becoming verified
    // after a successful reloadUser() call.
    when(() => user.emailVerified).thenReturn(true);

    when(() => authService.currentUser).thenReturn(user);

    notifier.refresh();

    await tester.pumpAndSettle();

    expect(notifier.isEmailVerified, isTrue);

    expect(router.routeInformationProvider.value.uri.path, AppRoutes.home);

    expect(find.text('Welcome to MediMate'), findsOneWidget);
  });
}
