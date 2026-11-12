abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String verifyEmail = '/verify-email';
  static const String home = '/home';

  static const String patients = '/patients';
  static const String newPatient = '/patients/new';
  static const String editPatientPattern = '/patients/:id/edit';

  static String editPatient(String id) =>
      '/patients/${Uri.encodeComponent(id)}/edit';
}
