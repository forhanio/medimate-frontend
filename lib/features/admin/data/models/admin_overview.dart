class AdminOverview {
  const AdminOverview({
    required this.users,
    required this.patients,
    required this.medicines,
    required this.prescriptions,
    required this.doseSchedules,
    required this.doseLogs,
    required this.activePharmacies,
    required this.communityPosts,
  });

  final int users;
  final int patients;
  final int medicines;
  final int prescriptions;
  final int doseSchedules;
  final int doseLogs;
  final int activePharmacies;
  final int communityPosts;

  factory AdminOverview.fromJson(Map<String, dynamic> json) {
    int count(String key) {
      final value = json[key];
      final parsed = value is int ? value : int.tryParse('$value');
      if (parsed == null || parsed < 0) {
        throw FormatException('Invalid admin overview field: $key');
      }
      return parsed;
    }

    return AdminOverview(
      users: count('users'),
      patients: count('patients'),
      medicines: count('medicines'),
      prescriptions: count('prescriptions'),
      doseSchedules: count('dose_schedules'),
      doseLogs: count('dose_logs'),
      activePharmacies: count('active_pharmacies'),
      communityPosts: count('community_posts'),
    );
  }
}
