import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/core/routing/app_routes.dart';
import 'package:medimate_app/core/routing/auth_route_policy.dart';

void main() {
  const patientId = '123e4567-e89b-42d3-a456-426614174000';
  const medicineId = '123e4567-e89b-42d3-a456-426614174001';

  final paths = [
    AppRoutes.medicines(patientId),
    AppRoutes.newMedicine(patientId),
    AppRoutes.editMedicine(patientId, medicineId),
  ];

  group('Medicine route security', () {
    for (final path in paths) {
      test('signed-out user cannot access $path', () {
        expect(
          AuthRoutePolicy.redirect(
            location: path,
            isSignedIn: false,
            isEmailVerified: false,
          ),
          AppRoutes.login,
        );
      });

      test('unverified user cannot access $path', () {
        expect(
          AuthRoutePolicy.redirect(
            location: path,
            isSignedIn: true,
            isEmailVerified: false,
          ),
          AppRoutes.verifyEmail,
        );
      });

      test('verified user may navigate to $path', () {
        expect(
          AuthRoutePolicy.redirect(
            location: path,
            isSignedIn: true,
            isEmailVerified: true,
          ),
          isNull,
        );
      });
    }

    test('medicine route helpers generate correct paths', () {
      expect(AppRoutes.medicines(patientId), '/patients/$patientId/medicines');
      expect(
        AppRoutes.newMedicine(patientId),
        '/patients/$patientId/medicines/new',
      );
      expect(
        AppRoutes.editMedicine(patientId, medicineId),
        '/patients/$patientId/medicines/$medicineId/edit',
      );
    });

    test('unknown medicine subroute retains home fallback', () {
      expect(
        AuthRoutePolicy.redirect(
          location: '/patients/$patientId/medicines/unknown',
          isSignedIn: true,
          isEmailVerified: true,
        ),
        AppRoutes.home,
      );
    });
  });
}
