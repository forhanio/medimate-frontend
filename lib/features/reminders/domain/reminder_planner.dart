import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../doses/data/models/dose_schedule_model.dart';
import '../../doses/domain/dose_occurrence.dart';

/// An upcoming scheduled occurrence. This is a preview, not an OS alarm.
class UpcomingDose {
  const UpcomingDose({required this.schedule, required this.whenUtc});

  final DoseScheduleModel schedule;
  final DateTime whenUtc;
}

/// Stateless reminder planning. It does not contact APIs or schedule notifications.
///
/// The date must be calculated in each schedule's own IANA timezone, not the
/// phone timezone. Invalid DST dates are ignored rather than inventing doses.
List<UpcomingDose> planUpcomingDoses(
  Iterable<DoseScheduleModel> schedules, {
  required DateTime now,
  int daysAhead = 7,
  int maxResults = 10,
}) {
  if (daysAhead < 1 || daysAhead > 30 || maxResults < 1 || maxResults > 200) {
    throw ArgumentError('Invalid reminder planning limits');
  }
  tzdata.initializeTimeZones();
  final nowUtc = now.toUtc();
  final planned = <UpcomingDose>[];
  for (final schedule in schedules) {
    if (!schedule.isActive) continue;
    final location = tz.getLocation(schedule.timezone);
    final localNow = tz.TZDateTime.from(nowUtc, location);
    // Work from *calendar dates* in the schedule zone. Do not add 24h to a
    // TZDateTime across DST: a local day may be 23 or 25 hours.
    final firstDay = DateTime.utc(localNow.year, localNow.month, localNow.day);
    for (var offset = 0; offset < daysAhead; offset++) {
      final date = firstDay.add(Duration(days: offset));
      final dateText =
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
      if (dateText.compareTo(schedule.startDate) < 0 ||
          (schedule.endDate != null &&
              dateText.compareTo(schedule.endDate!) > 0)) {
        continue;
      }
      if (schedule.frequencyType == 'WEEKLY' &&
          !(schedule.daysOfWeek ?? const <int>[]).contains(date.weekday)) {
        continue;
      }
      // The backend rejects ambiguous DST time. The current occurrence helper
      // catches nonexistent DST time. Do not infer a missing/ambiguous instant.
      try {
        final whenUtc = scheduledOccurrenceUtc(schedule, date);
        if (whenUtc.isAfter(nowUtc)) {
          planned.add(UpcomingDose(schedule: schedule, whenUtc: whenUtc));
        }
      } on FormatException {
        // Only invalid occurrence dates are omitted.
      }
    }
  }
  planned.sort((a, b) {
    final compare = a.whenUtc.compareTo(b.whenUtc);
    return compare != 0 ? compare : a.schedule.id.compareTo(b.schedule.id);
  });
  return planned.take(maxResults).toList(growable: false);
}
