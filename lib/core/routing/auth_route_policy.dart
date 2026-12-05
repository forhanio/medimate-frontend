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

    final isDoseRoute = RegExp(
      r'^/patients/[^/]+/medicines/[^/]+/dose-schedules'
      r'(?:/new|/[^/]+/(?:edit|history))?$',
    ).hasMatch(location);

    final isPrescriptionRoute = location == AppRoutes.prescriptions;
    final isHealthAssistantRoute = location == AppRoutes.healthAssistant;
    final isAdminDashboardRoute = location == AppRoutes.adminDashboard;
    final isProfileFamilyRoute =
        location == AppRoutes.profile || location == AppRoutes.family;
    final isReportsRoute = location == AppRoutes.reports;
    final isCommunityRoute =
        location == AppRoutes.community ||
        location == AppRoutes.communityNewPost ||
        RegExp(r'^/community/posts/[^/]+$').hasMatch(location);
    final isPharmacyRoute =
        location == AppRoutes.pharmacies ||
        RegExp(r'^/pharmacies/[^/]+$').hasMatch(location);

    if (location == AppRoutes.home ||
        isPatientRoute ||
        isMedicineRoute ||
        isDoseRoute ||
        isPrescriptionRoute ||
        isHealthAssistantRoute ||
        isAdminDashboardRoute ||
        isProfileFamilyRoute ||
        isReportsRoute ||
        isPharmacyRoute ||
        isCommunityRoute) {
      return null;
    }

    return AppRoutes.home;
  }
}
