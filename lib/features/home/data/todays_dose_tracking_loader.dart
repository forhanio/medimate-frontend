import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/doses/data/services/dose_log_api_service.dart';
import 'package:medimate_app/features/doses/data/services/dose_schedule_api_service.dart';
import 'package:medimate_app/features/doses/domain/dose_occurrence.dart';
import 'package:medimate_app/features/medicines/data/services/medicine_api_service.dart';

/// An occurrence on the phone's local calendar day; status is server-recorded.
class TodayTrackingDose {
  const TodayTrackingDose({
    required this.medicineName,
    required this.scheduleId,
    required this.whenUtc,
    required this.amount,
    required this.unit,
    this.status,
  });

  final String medicineName;
  final String scheduleId;
  final DateTime whenUtc;
  final double amount;
  final String unit;
  final String? status;

  bool isDue(DateTime now) => !whenUtc.isAfter(now.toUtc());

  TodayTrackingDose withStatus(String outcome) => TodayTrackingDose(
    medicineName: medicineName,
    scheduleId: scheduleId,
    whenUtc: whenUtc,
    amount: amount,
    unit: unit,
    status: outcome,
  );
}

/// Authenticated, read-only loading. Includes already-due occurrences unlike
/// the separate *upcoming* planner. Nothing is written until the user taps.
class TodaysDoseTrackingLoader {
  TodaysDoseTrackingLoader({ApiClient? client})
    : _client = client ?? ApiClient(authService: FirebaseAuthService());
  final ApiClient _client;

  Future<List<TodayTrackingDose>> load({DateTime? now}) async {
    final current = now ?? DateTime.now();
    final start = DateTime(current.year, current.month, current.day);
    final end = DateTime(current.year, current.month, current.day + 1);
    final patientsResponse = (await _client.get('/api/patients')).data;
    if (patientsResponse is! Map<String, dynamic> ||
        patientsResponse['success'] != true ||
        patientsResponse['data'] is! List) {
      throw const FormatException('Invalid patient list');
    }
    final patients = patientsResponse['data'] as List;
    if (patients.length > 100) {
      throw const FormatException('Too many patients');
    }

    final medicines = MedicineApiService(_client);
    final schedules = DoseScheduleApiService(_client);
    final logs = DoseLogApiService(_client);
    final result = <TodayTrackingDose>[];
    var visitedSchedules = 0;

    for (final patient in patients) {
      if (patient is! Map<String, dynamic> || patient['id'] is! String) {
        throw const FormatException('Invalid patient');
      }
      final ownedMedicines = await medicines.getMedicines(
        patient['id'] as String,
      );
      for (final medicine in ownedMedicines) {
        if (!medicine.isActive) continue;
        final ownedSchedules = await schedules.list(medicine.id);
        for (final schedule in ownedSchedules) {
          if (!schedule.isActive) continue;
          visitedSchedules++;
          if (visitedSchedules > 100) {
            throw const FormatException(
              'Too many schedules for this dashboard',
            );
          }
          // The phone's today may overlap adjacent calendar dates in the
          // schedule's IANA timezone (e.g. Dhaka vs New York).
          final occurrences = <DateTime>[];
          for (var offset = -1; offset <= 1; offset++) {
            final localDate = DateTime(
              current.year,
              current.month,
              current.day + offset,
            );
            try {
              final instant = scheduledOccurrenceUtc(schedule, localDate);
              final phoneTime = instant.toLocal();
              if (!phoneTime.isBefore(start) && phoneTime.isBefore(end)) {
                occurrences.add(instant);
              }
            } on FormatException {
              // Outside date range or unselected weekly day.
            }
          }
          if (occurrences.isEmpty) continue;
          final history = await logs.history(schedule.id);
          final recorded = {
            for (final entry in history)
              entry.scheduledFor.toUtc().millisecondsSinceEpoch: entry.status,
          };
          for (final instant in occurrences) {
            result.add(
              TodayTrackingDose(
                medicineName: medicine.name,
                scheduleId: schedule.id,
                whenUtc: instant,
                amount: schedule.doseAmount,
                unit: schedule.doseUnit,
                status: recorded[instant.toUtc().millisecondsSinceEpoch],
              ),
            );
          }
        }
      }
    }
    result.sort((a, b) => a.whenUtc.compareTo(b.whenUtc));
    return List.unmodifiable(result.take(40));
  }
}
