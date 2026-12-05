import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/doses/data/services/dose_schedule_api_service.dart';
import 'package:medimate_app/features/doses/data/models/dose_schedule_model.dart';
import 'package:medimate_app/features/medicines/data/services/medicine_api_service.dart';
import 'package:medimate_app/features/reminders/domain/reminder_planner.dart';
import 'package:medimate_app/features/reminders/domain/notification_sync_plan.dart';
import 'package:medimate_app/features/reminders/data/android_dose_notifications.dart';
import 'package:flutter/foundation.dart';

import 'dart:io';

/// Upcoming occurrences across owned active medicines, in the phone's local day.
/// Read-only: does not create dose logs or Android notification alarms.
class HomeUpcomingDose {
  const HomeUpcomingDose({required this.medicineName, required this.dose});

  final String medicineName;
  final UpcomingDose dose;
}

class TodaysDosesLoader {
  TodaysDosesLoader({ApiClient? client})
    : _client = client ?? ApiClient(authService: FirebaseAuthService());

  final ApiClient _client;

  Future<List<HomeUpcomingDose>> load({DateTime? now}) async {
    final localNow = now ?? DateTime.now();
    final dateStart = DateTime(localNow.year, localNow.month, localNow.day);
    final dateEnd = DateTime(localNow.year, localNow.month, localNow.day + 1);
    final patientResponse = await _client.get('/api/patients');
    final patientBody = patientResponse.data;
    if (patientBody is! Map<String, dynamic> ||
        patientBody['success'] != true ||
        patientBody['data'] is! List) {
      throw const FormatException('Invalid patient list response');
    }
    final medicines = MedicineApiService(_client);
    final schedules = DoseScheduleApiService(_client);
    final items = <HomeUpcomingDose>[];
    final activeSchedules = <DoseScheduleModel>[];
    final patients = patientBody['data'] as List<dynamic>;
    // This is deliberately bounded, to prevent accidentally loading huge datasets.
    if (patients.length > 100) {
      throw const FormatException('Too many patients to show on dashboard');
    }
    for (final patient in patients) {
      if (patient is! Map<String, dynamic> || patient['id'] is! String) {
        throw const FormatException('Invalid patient record');
      }
      final ownedMedicines = await medicines.getMedicines(
        patient['id'] as String,
      );
      for (final medicine in ownedMedicines) {
        if (!medicine.isActive) continue;
        final ownedSchedules = await schedules.list(medicine.id);
        activeSchedules.addAll(ownedSchedules);
        // Local-day boundaries can differ from the schedule's timezone;
        // searching three schedule-local calendar dates covers the offset.
        final upcoming = planUpcomingDoses(
          ownedSchedules,
          now: localNow,
          daysAhead: 3,
          maxResults: 200,
        );
        for (final dose in upcoming) {
          final at = dose.whenUtc.toLocal();
          if (!at.isBefore(dateStart) && at.isBefore(dateEnd)) {
            items.add(
              HomeUpcomingDose(medicineName: medicine.name, dose: dose),
            );
          }
        }
      }
    }
    // Only after the complete authenticated fetch succeeds; never cancel
    // existing alarms due to a partial network failure.
    if (Platform.isAndroid) {
      final owner = FirebaseAuthService().currentUser?.uid;
      if (owner != null) {
        try {
          final desired = desiredDoseNotifications(
            activeSchedules,
            now: localNow,
          );
          await const AndroidDoseNotifications().synchronize(
            desired,
            owner: owner,
          );
        } catch (error) {
          // Dashboard stays readable if Android notifications are unavailable.
          debugPrint(
            'Medication reminder synchronization unavailable: ${error.runtimeType}',
          );
        }
      }
    }
    items.sort((a, b) => a.dose.whenUtc.compareTo(b.dose.whenUtc));
    return List.unmodifiable(items.take(20));
  }
}
