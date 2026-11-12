import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/core/routing/app_routes.dart';
import 'package:medimate_app/core/routing/auth_route_policy.dart';

void main() {
  const patientRoutes = <String>[
    AppRoutes.patients,
    AppRoutes.newPatient,
    '/patients/123e4567-e89b-42d3-a456-426614174000/edit',
  ];

  group('Patient navigation policy', () {
    for (final route in patientRoutes) {
      test('signed-out user cannot access $route', () {
        final redirect = AuthRoutePolicy.redirect(
          location: route,
          isSignedIn: false,
          isEmailVerified: false,
        );

        expect(redirect, AppRoutes.login);
      });

      test('unverified user cannot access $route', () {
        final redirect = AuthRoutePolicy.redirect(
          location: route,
          isSignedIn: true,
          isEmailVerified: false,
        );

        expect(redirect, AppRoutes.verifyEmail);
      });

      test('verified user can access $route', () {
        final redirect = AuthRoutePolicy.redirect(
          location: route,
          isSignedIn: true,
          isEmailVerified: true,
        );

        expect(redirect, isNull);
      });
    }

    test('unknown route retains home fallback', () {
      final redirect = AuthRoutePolicy.redirect(
        location: '/unknown-protected-route',
        isSignedIn: true,
        isEmailVerified: true,
      );

      expect(redirect, AppRoutes.home);
    });

    test('patient edit path helper creates expected path', () {
      expect(
        AppRoutes.editPatient('123e4567-e89b-42d3-a456-426614174000'),
        '/patients/123e4567-e89b-42d3-a456-426614174000/edit',
      );
    });
  });
}
