import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/core/routing/app_routes.dart';
import 'package:medimate_app/core/routing/auth_route_policy.dart';

void main() {
  group('Prescription authentication route policy', () {
    test('allows signed-in and verified users', () {
      final redirect = AuthRoutePolicy.redirect(
        location: AppRoutes.prescriptions,
        isSignedIn: true,
        isEmailVerified: true,
      );

      expect(redirect, isNull);
    });

    test('redirects anonymous users to login', () {
      final redirect = AuthRoutePolicy.redirect(
        location: AppRoutes.prescriptions,
        isSignedIn: false,
        isEmailVerified: false,
      );

      expect(redirect, AppRoutes.login);
    });

    test('redirects unverified users to email verification', () {
      final redirect = AuthRoutePolicy.redirect(
        location: AppRoutes.prescriptions,
        isSignedIn: true,
        isEmailVerified: false,
      );

      expect(redirect, AppRoutes.verifyEmail);
    });

    test('continues to protect unknown routes', () {
      final redirect = AuthRoutePolicy.redirect(
        location: '/unknown-protected-route',
        isSignedIn: true,
        isEmailVerified: true,
      );

      expect(redirect, AppRoutes.home);
    });
  });
}
