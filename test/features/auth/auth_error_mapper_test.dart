import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:medimate_app/features/auth/data/utils/auth_error_mapper.dart';

void main() {
  group('AuthErrorMapper', () {
    test('maps invalid credentials to generic login error', () {
      final error = FirebaseAuthException(code: 'invalid-credential');

      expect(
        AuthErrorMapper.message(error),
        'Invalid email or password. Please try again.',
      );
    });

    test('maps user-not-found to the same login error', () {
      final error = FirebaseAuthException(code: 'user-not-found');

      expect(
        AuthErrorMapper.message(error),
        'Invalid email or password. Please try again.',
      );
    });

    test('maps weak password', () {
      final error = FirebaseAuthException(code: 'weak-password');

      expect(
        AuthErrorMapper.message(error),
        'Please choose a stronger password.',
      );
    });

    test('maps too many requests', () {
      final error = FirebaseAuthException(code: 'too-many-requests');

      expect(
        AuthErrorMapper.message(error),
        'Too many attempts. Please try again later.',
      );
    });

    test('maps network failure', () {
      final error = FirebaseAuthException(code: 'network-request-failed');

      expect(
        AuthErrorMapper.message(error),
        'Network error. Check your internet connection.',
      );
    });

    test('uses fallback for unknown Firebase error', () {
      final error = FirebaseAuthException(code: 'unknown-error-code');

      expect(
        AuthErrorMapper.message(error),
        'Authentication failed. Please try again.',
      );
    });

    test('uses fallback for non-Firebase errors', () {
      expect(
        AuthErrorMapper.message(Exception('unexpected')),
        'Something went wrong. Please try again.',
      );
    });
  });
}
