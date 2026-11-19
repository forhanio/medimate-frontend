abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String verifyEmail = '/verify-email';
  static const String home = '/home';

  static const String patients = '/patients';
  static const String prescriptions = '/prescriptions';
  static const String newPatient = '/patients/new';
  static const String editPatientPattern = '/patients/:id/edit';

  static String editPatient(String id) =>
      '/patients/${Uri.encodeComponent(id)}/edit';

  static const String medicinesPattern = '/patients/:patientId/medicines';
  static const String newMedicinePattern = '/patients/:patientId/medicines/new';
  static const String editMedicinePattern =
      '/patients/:patientId/medicines/:medicineId/edit';

  static String medicines(String patientId) =>
      '/patients/${Uri.encodeComponent(patientId)}/medicines';

  static String newMedicine(String patientId) => '${medicines(patientId)}/new';

  static String editMedicine(String patientId, String medicineId) =>
      '${medicines(patientId)}/${Uri.encodeComponent(medicineId)}/edit';
}
