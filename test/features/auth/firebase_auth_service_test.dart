import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

class MockUser extends Mock implements User {}

class MockUserCredential extends Mock implements UserCredential {}

void main() {
  late MockFirebaseAuth mockAuth;
  late FirebaseAuthService service;

  setUp(() {
    mockAuth = MockFirebaseAuth();
    service = FirebaseAuthService(firebaseAuth: mockAuth);
  });

  group('FirebaseAuthService', () {
    test('register trims email and sends verification', () async {
      final user = MockUser();
      final credential = MockUserCredential();

      when(() => credential.user).thenReturn(user);
      when(() => user.sendEmailVerification()).thenAnswer((_) async {});

      when(
        () => mockAuth.createUserWithEmailAndPassword(
          email: 'test@example.com',
          password: 'Password123!',
        ),
      ).thenAnswer((_) async => credential);

      final result = await service.register(
        email: '  test@example.com  ',
        password: 'Password123!',
      );

      expect(result, same(credential));

      verify(
        () => mockAuth.createUserWithEmailAndPassword(
          email: 'test@example.com',
          password: 'Password123!',
        ),
      ).called(1);

      verify(() => user.sendEmailVerification()).called(1);
    });

    test('login trims email', () async {
      final credential = MockUserCredential();

      when(
        () => mockAuth.signInWithEmailAndPassword(
          email: 'test@example.com',
          password: 'Password123!',
        ),
      ).thenAnswer((_) async => credential);

      final result = await service.login(
        email: ' test@example.com ',
        password: 'Password123!',
      );

      expect(result, same(credential));

      verify(
        () => mockAuth.signInWithEmailAndPassword(
          email: 'test@example.com',
          password: 'Password123!',
        ),
      ).called(1);
    });

    test('sendEmailVerification requires a signed-in user', () async {
      when(() => mockAuth.currentUser).thenReturn(null);

      await expectLater(
        service.sendEmailVerification(),
        throwsA(
          isA<FirebaseAuthException>().having(
            (error) => error.code,
            'code',
            'user-not-signed-in',
          ),
        ),
      );
    });

    test('sendEmailVerification sends email for current user', () async {
      final user = MockUser();

      when(() => mockAuth.currentUser).thenReturn(user);
      when(() => user.sendEmailVerification()).thenAnswer((_) async {});

      await service.sendEmailVerification();

      verify(() => user.sendEmailVerification()).called(1);
    });

    test('password reset trims email', () async {
      when(() => mockAuth.sendPasswordResetEmail(email: 'test@example.com'))
          .thenAnswer((_) async {});

      await service.sendPasswordResetEmail(' test@example.com ');

      verify(() => mockAuth.sendPasswordResetEmail(email: 'test@example.com'))
          .called(1);
    });

    test('logout signs out from Firebase', () async {
      when(() => mockAuth.signOut()).thenAnswer((_) async {});

      await service.logout();

      verify(() => mockAuth.signOut()).called(1);
    });
  });
}
