abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String verifyEmail = '/verify-email';
  static const String home = '/home';

  static const String patients = '/patients';
  static const String prescriptions = '/prescriptions';
  static const String pharmacies = '/pharmacies';
  static const String community = '/community';
  static const String healthAssistant = '/health-assistant';
  static const String adminDashboard = '/admin';
  static const String profile = '/profile';
  static const String family = '/family';
  static const String reports = '/reports';
  static const String communityNewPost = '/community/new';
  static const String communityPostPattern = '/community/posts/:id';
  static String communityPost(String id) =>
      '/community/posts/${Uri.encodeComponent(id)}';
  static const String pharmacyDetailsPattern = '/pharmacies/:id';
  static String pharmacyDetails(String id) =>
      '/pharmacies/${Uri.encodeComponent(id)}';
  static const String newPatient = '/patients/new';
  static const String editPatientPattern = '/patients/:id/edit';

  static String editPatient(String id) =>
      '/patients/${Uri.encodeComponent(id)}/edit';

  static const String doseSchedulesPattern =
      '/patients/:patientId/medicines/:medicineId/dose-schedules';
  static const String newDoseSchedulePattern =
      '/patients/:patientId/medicines/:medicineId/dose-schedules/new';
  static const String editDoseSchedulePattern =
      '/patients/:patientId/medicines/:medicineId/dose-schedules/:scheduleId/edit';
  static const String doseHistoryPattern =
      '/patients/:patientId/medicines/:medicineId/dose-schedules/:scheduleId/history';

  static String doseSchedules(String patientId, String medicineId) =>
      '${medicines(patientId)}/${Uri.encodeComponent(medicineId)}/dose-schedules';
  static String newDoseSchedule(String patientId, String medicineId) =>
      '${doseSchedules(patientId, medicineId)}/new';
  static String editDoseSchedule(
    String patientId,
    String medicineId,
    String scheduleId,
  ) =>
      '${doseSchedules(patientId, medicineId)}/${Uri.encodeComponent(scheduleId)}/edit';
  static String doseHistory(
    String patientId,
    String medicineId,
    String scheduleId,
  ) =>
      '${doseSchedules(patientId, medicineId)}/${Uri.encodeComponent(scheduleId)}/history';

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
