import 'app_routes.dart';

abstract final class AuthRoutePolicy {
  static String? redirect({
    required String location,
    required bool isSignedIn,
    required bool isEmailVerified,
  }) {
    final isPublicRoute =
        location == AppRoutes.splash ||
        location == AppRoutes.login ||
        location == AppRoutes.register;

    if (!isSignedIn) {
      if (isPublicRoute) return null;
      return AppRoutes.login;
    }

    if (!isEmailVerified) {
      if (location == AppRoutes.verifyEmail) return null;
      return AppRoutes.verifyEmail;
    }

    if (location == AppRoutes.home) return null;

    return AppRoutes.home;
  }
}
