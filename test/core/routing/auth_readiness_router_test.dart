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

  testWidgets('protected route stays on splash until auth resolves', (
    tester,
  ) async {
    final router = AppRouter.createRouter(authNotifier: notifier);
    addTearDown(router.dispose);

    await tester.pumpWidget(MediMateApp(router: router));

    router.go(AppRoutes.home);
    await tester.pumpAndSettle();

    expect(notifier.isReady, isFalse);
    expect(router.routeInformationProvider.value.uri.path, AppRoutes.splash);

    final user = MockUser();
    when(() => user.emailVerified).thenReturn(true);

    authEvents.add(user);
    await tester.pumpAndSettle();

    expect(notifier.isReady, isTrue);
    expect(router.routeInformationProvider.value.uri.path, AppRoutes.home);
  });

  testWidgets('signed-out auth resolution enforces login protection', (
    tester,
  ) async {
    final router = AppRouter.createRouter(authNotifier: notifier);
    addTearDown(router.dispose);

    await tester.pumpWidget(MediMateApp(router: router));

    expect(notifier.isReady, isFalse);

    authEvents.add(null);
    await tester.pumpAndSettle();

    expect(notifier.isReady, isTrue);

    router.go(AppRoutes.home);
    await tester.pumpAndSettle();

    expect(router.routeInformationProvider.value.uri.path, AppRoutes.login);
  });
}
