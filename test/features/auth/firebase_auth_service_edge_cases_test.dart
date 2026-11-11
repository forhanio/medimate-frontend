import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

class MockUser extends Mock implements User {}

void main() {
  late MockFirebaseAuth mockAuth;
  late FirebaseAuthService service;

  setUp(() {
    mockAuth = MockFirebaseAuth();
    service = FirebaseAuthService(firebaseAuth: mockAuth);
  });

  group('FirebaseAuthService edge cases', () {
    test('getIdToken returns token for signed-in user', () async {
      final user = MockUser();

      when(() => mockAuth.currentUser).thenReturn(user);
      when(() => user.getIdToken()).thenAnswer((_) async => 'test-id-token');

      final token = await service.getIdToken();

      expect(token, 'test-id-token');
      verify(() => user.getIdToken()).called(1);
    });

    test('getIdToken returns null without a user', () async {
      when(() => mockAuth.currentUser).thenReturn(null);

      final token = await service.getIdToken();

      expect(token, isNull);
    });

    test('reloadUser refreshes current user', () async {
      final user = MockUser();

      when(() => mockAuth.currentUser).thenReturn(user);
      when(() => user.reload()).thenAnswer((_) async {});

      await service.reloadUser();

      verify(() => user.reload()).called(1);
    });

    test('login propagates FirebaseAuthException', () async {
      when(
        () => mockAuth.signInWithEmailAndPassword(
          email: 'test@example.com',
          password: 'wrong-password',
        ),
      ).thenAnswer(
        (_) async => throw FirebaseAuthException(code: 'invalid-credential'),
      );

      await expectLater(
        service.login(email: 'test@example.com', password: 'wrong-password'),
        throwsA(
          isA<FirebaseAuthException>().having(
            (error) => error.code,
            'code',
            'invalid-credential',
          ),
        ),
      );
    });
  });
}
