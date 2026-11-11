import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:medimate_app/core/routing/auth_route_notifier.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';

class MockAuthService extends Mock implements FirebaseAuthService {}

class MockUser extends Mock implements User {}

void main() {
  late MockAuthService mockAuthService;
  late StreamController<User?> controller;
  late AuthRouteNotifier notifier;

  setUp(() {
    mockAuthService = MockAuthService();
    controller = StreamController<User?>.broadcast(sync: true);

    when(() => mockAuthService.currentUser).thenReturn(null);
    when(() => mockAuthService.authStateChanges)
        .thenAnswer((_) => controller.stream);

    notifier = AuthRouteNotifier(mockAuthService);
  });

  tearDown(() async {
    notifier.dispose();
    await controller.close();
  });

  test('starts before initial auth event is resolved', () {
    expect(notifier.isReady, isFalse);
  });

  test('becomes ready after first signed-out auth event', () {
    expect(notifier.isReady, isFalse);

    controller.add(null);

    expect(notifier.isReady, isTrue);
    expect(notifier.isSignedIn, isFalse);
  });

  test('starts with signed-out state', () {
    expect(notifier.isSignedIn, isFalse);
    expect(notifier.isEmailVerified, isFalse);
  });

  test('tracks verified Firebase user', () {
    final user = MockUser();

    when(() => user.emailVerified).thenReturn(true);

    controller.add(user);

    expect(notifier.isSignedIn, isTrue);
    expect(notifier.isEmailVerified, isTrue);
  });

  test('tracks unverified Firebase user', () {
    final user = MockUser();

    when(() => user.emailVerified).thenReturn(false);

    controller.add(user);

    expect(notifier.isSignedIn, isTrue);
    expect(notifier.isEmailVerified, isFalse);
  });

  test('refresh updates authentication state', () {
    final user = MockUser();

    when(() => user.emailVerified).thenReturn(true);
    when(() => mockAuthService.currentUser).thenReturn(user);

    notifier.refresh();

    expect(notifier.isSignedIn, isTrue);
    expect(notifier.isEmailVerified, isTrue);
  });

  test('sign-out event clears authentication state', () {
    final user = MockUser();

    when(() => user.emailVerified).thenReturn(true);

    controller.add(user);
    controller.add(null);

    expect(notifier.isSignedIn, isFalse);
    expect(notifier.isEmailVerified, isFalse);
  });
}
