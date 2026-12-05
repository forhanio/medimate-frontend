import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/screens/email_verification_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/family/presentation/screens/family_screen.dart';
import '../../features/reports/presentation/screens/reports_screen.dart';
import '../../features/prescription/presentation/screens/prescription_list_screen.dart';
import '../../features/pharmacy/presentation/screens/pharmacy_list_screen.dart';
import '../../features/community/presentation/screens/community_feed_screen.dart';
import '../../features/community/presentation/screens/community_post_details_screen.dart';
import '../../features/community/presentation/screens/community_post_form_screen.dart';
import '../../features/ai/presentation/screens/health_assistant_screen.dart';
import '../../features/admin/presentation/screens/admin_dashboard_screen.dart';
import '../../features/pharmacy/presentation/screens/pharmacy_details_screen.dart';
import '../../features/patients/presentation/screens/patient_list_screen.dart';
import '../../features/patients/presentation/screens/patient_form_screen.dart';
import '../../features/medicines/presentation/screens/medicine_list_screen.dart';
import '../../features/medicines/presentation/screens/medicine_form_screen.dart';
import '../../features/doses/presentation/screens/dose_schedule_list_screen.dart';
import '../../features/doses/presentation/screens/dose_schedule_form_screen.dart';
import '../../features/doses/presentation/screens/dose_log_history_screen.dart';
import 'app_routes.dart';
import 'auth_route_notifier.dart';
import 'auth_route_policy.dart';

abstract final class AppRouter {
  // Default router retained for existing Firebase-free widget tests.
  // Production must use createRouter with an auth notifier.
  static final GoRouter router = createRouter();

  static GoRouter createRouter({AuthRouteNotifier? authNotifier}) {
    return GoRouter(
      initialLocation: AppRoutes.splash,
      refreshListenable: authNotifier,
      redirect: (context, state) {
        if (authNotifier == null) {
          return null;
        }

        // Keep protected routes hidden until Firebase
        // emits its initial authentication state.
        if (!authNotifier.isReady) {
          return state.uri.path == AppRoutes.splash ? null : AppRoutes.splash;
        }

        return AuthRoutePolicy.redirect(
          location: state.uri.path,
          isSignedIn: authNotifier.isSignedIn,
          isEmailVerified: authNotifier.isEmailVerified,
        );
      },
      routes: [
        GoRoute(
          path: AppRoutes.splash,
          builder: (context, state) => const SplashScreen(),
        ),
        GoRoute(
          path: AppRoutes.login,
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: AppRoutes.register,
          builder: (context, state) => const RegisterScreen(),
        ),
        GoRoute(
          path: AppRoutes.verifyEmail,
          builder: (context, state) => EmailVerificationScreen(
            onVerificationRefreshed: authNotifier?.refresh,
          ),
        ),
        GoRoute(
          path: AppRoutes.home,
          builder: (context, state) => const HomeScreen(),
        ),
        GoRoute(
          path: AppRoutes.profile,
          builder: (context, state) => const ProfileScreen(),
        ),
        GoRoute(
          path: AppRoutes.family,
          builder: (context, state) => const FamilyScreen(),
        ),
        GoRoute(
          path: AppRoutes.reports,
          builder: (context, state) => const ReportsScreen(),
        ),
        GoRoute(
          path: AppRoutes.healthAssistant,
          builder: (context, state) => const HealthAssistantScreen(),
        ),
        GoRoute(
          path: AppRoutes.adminDashboard,
          builder: (context, state) => const AdminDashboardScreen(),
        ),
        GoRoute(
          path: AppRoutes.patients,
          builder: (context, state) => const PatientListScreen(),
        ),
        GoRoute(
          path: AppRoutes.prescriptions,
          builder: (context, state) => const PrescriptionListScreen(),
        ),
        GoRoute(
          path: AppRoutes.community,
          builder: (context, state) => const CommunityFeedScreen(),
        ),
        GoRoute(
          path: AppRoutes.communityNewPost,
          builder: (context, state) => const CommunityPostFormScreen(),
        ),
        GoRoute(
          path: AppRoutes.communityPostPattern,
          builder: (context, state) =>
              CommunityPostDetailsScreen(postId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.pharmacies,
          builder: (context, state) => const PharmacyListScreen(),
        ),
        GoRoute(
          path: AppRoutes.pharmacyDetailsPattern,
          builder: (context, state) =>
              PharmacyDetailsScreen(pharmacyId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: AppRoutes.newPatient,
          builder: (context, state) => const PatientFormScreen(),
        ),

        GoRoute(
          path: AppRoutes.doseSchedulesPattern,
          builder: (context, state) => DoseScheduleListScreen(
            patientId: state.pathParameters['patientId']!,
            medicineId: state.pathParameters['medicineId']!,
          ),
        ),
        GoRoute(
          path: AppRoutes.newDoseSchedulePattern,
          builder: (context, state) => DoseScheduleFormScreen(
            medicineId: state.pathParameters['medicineId']!,
          ),
        ),
        GoRoute(
          path: AppRoutes.editDoseSchedulePattern,
          builder: (context, state) => DoseScheduleFormScreen(
            medicineId: state.pathParameters['medicineId']!,
            scheduleId: state.pathParameters['scheduleId']!,
          ),
        ),
        GoRoute(
          path: AppRoutes.doseHistoryPattern,
          builder: (context, state) => DoseLogHistoryScreen(
            scheduleId: state.pathParameters['scheduleId']!,
          ),
        ),
        GoRoute(
          path: AppRoutes.newMedicinePattern,
          builder: (context, state) =>
              MedicineFormScreen(patientId: state.pathParameters['patientId']!),
        ),
        GoRoute(
          path: AppRoutes.editMedicinePattern,
          builder: (context, state) => MedicineFormScreen(
            patientId: state.pathParameters['patientId']!,
            medicineId: state.pathParameters['medicineId']!,
          ),
        ),
        GoRoute(
          path: AppRoutes.medicinesPattern,
          builder: (context, state) =>
              MedicineListScreen(patientId: state.pathParameters['patientId']!),
        ),
        GoRoute(
          path: AppRoutes.editPatientPattern,
          builder: (context, state) =>
              PatientFormScreen(patientId: state.pathParameters['id']),
        ),
      ],
    );
  }
}
