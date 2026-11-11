import 'package:firebase_auth/firebase_auth.dart';

abstract final class AuthErrorMapper {
  static String message(Object error) {
    if (error is! FirebaseAuthException) {
      return 'Something went wrong. Please try again.';
    }

    switch (error.code) {
      case 'email-already-in-use':
        return 'Unable to create this account. '
            'Try signing in or resetting your password.';

      case 'invalid-email':
        return 'Please enter a valid email address.';

      case 'weak-password':
        return 'Please choose a stronger password.';

      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Invalid email or password. Please try again.';

      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';

      case 'network-request-failed':
        return 'Network error. Check your internet connection.';

      case 'user-disabled':
        return 'This account is unavailable. Contact support.';

      case 'user-not-signed-in':
        return 'Please sign in to continue.';

      default:
        return 'Authentication failed. Please try again.';
    }
  }
}
