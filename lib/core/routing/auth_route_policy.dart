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

    final isPatientRoute =
        location == AppRoutes.patients ||
        location == AppRoutes.newPatient ||
        RegExp(r'^/patients/[^/]+/edit$').hasMatch(location);

    final isMedicineRoute = RegExp(
      r'^/patients/[^/]+/medicines'
      r'(?:/new|/[^/]+/edit)?$',
    ).hasMatch(location);

    final isPrescriptionRoute = location == AppRoutes.prescriptions;

    if (location == AppRoutes.home ||
        isPatientRoute ||
        isMedicineRoute ||
        isPrescriptionRoute) {
      return null;
    }

    return AppRoutes.home;
  }
}
