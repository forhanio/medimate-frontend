import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/screens/email_verification_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/prescription/presentation/screens/prescription_list_screen.dart';
import '../../features/patients/presentation/screens/patient_list_screen.dart';
import '../../features/patients/presentation/screens/patient_form_screen.dart';
import '../../features/medicines/presentation/screens/medicine_list_screen.dart';
import '../../features/medicines/presentation/screens/medicine_form_screen.dart';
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
          path: AppRoutes.patients,
          builder: (context, state) => const PatientListScreen(),
        ),
        GoRoute(
          path: AppRoutes.prescriptions,
          builder: (context, state) => const PrescriptionListScreen(),
        ),
        GoRoute(
          path: AppRoutes.newPatient,
          builder: (context, state) => const PatientFormScreen(),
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
