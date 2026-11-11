import 'package:flutter_test/flutter_test.dart';

import 'package:medimate_app/core/routing/app_routes.dart';
import 'package:medimate_app/core/routing/auth_route_policy.dart';

void main() {
  group('AuthRoutePolicy', () {
    test('signed-out user cannot access home', () {
      expect(
        AuthRoutePolicy.redirect(
          location: AppRoutes.home,
          isSignedIn: false,
          isEmailVerified: false,
        ),
        AppRoutes.login,
      );
    });

    test('signed-out user can access login', () {
      expect(
        AuthRoutePolicy.redirect(
          location: AppRoutes.login,
          isSignedIn: false,
          isEmailVerified: false,
        ),
        isNull,
      );
    });

    test('signed-out user can access registration', () {
      expect(
        AuthRoutePolicy.redirect(
          location: AppRoutes.register,
          isSignedIn: false,
          isEmailVerified: false,
        ),
        isNull,
      );
    });

    test('signed-out user cannot access verification', () {
      expect(
        AuthRoutePolicy.redirect(
          location: AppRoutes.verifyEmail,
          isSignedIn: false,
          isEmailVerified: false,
        ),
        AppRoutes.login,
      );
    });

    test('unverified user cannot access home', () {
      expect(
        AuthRoutePolicy.redirect(
          location: AppRoutes.home,
          isSignedIn: true,
          isEmailVerified: false,
        ),
        AppRoutes.verifyEmail,
      );
    });

    test('unverified user can access verification screen', () {
      expect(
        AuthRoutePolicy.redirect(
          location: AppRoutes.verifyEmail,
          isSignedIn: true,
          isEmailVerified: false,
        ),
        isNull,
      );
    });

    test('verified user can access home', () {
      expect(
        AuthRoutePolicy.redirect(
          location: AppRoutes.home,
          isSignedIn: true,
          isEmailVerified: true,
        ),
        isNull,
      );
    });

    test('verified user is redirected away from login', () {
      expect(
        AuthRoutePolicy.redirect(
          location: AppRoutes.login,
          isSignedIn: true,
          isEmailVerified: true,
        ),
        AppRoutes.home,
      );
    });
  });
}
