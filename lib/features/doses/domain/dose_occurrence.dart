import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/models/dose_schedule_model.dart';

bool _initialized = false;

/// Resolves a schedule-local occurrence using its IANA timezone.
/// DST repeated times are rejected by the backend; UI surfaces 422 gracefully.
DateTime scheduledOccurrenceUtc(DoseScheduleModel schedule, DateTime day) {
  if (!_initialized) {
    tzdata.initializeTimeZones();
    _initialized = true;
  }
  final date =
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
  if (date.compareTo(schedule.startDate) < 0 ||
      (schedule.endDate != null && date.compareTo(schedule.endDate!) > 0)) {
    throw const FormatException('Date is outside the schedule range');
  }
  if (schedule.frequencyType == 'WEEKLY' &&
      !(schedule.daysOfWeek ?? const <int>[]).contains(day.weekday)) {
    throw const FormatException('Date is not a scheduled weekday');
  }
  final parts = schedule.timeHHmm.split(':').map(int.parse).toList();
  final location = tz.getLocation(schedule.timezone);
  final occurrence = tz.TZDateTime(
    location,
    day.year,
    day.month,
    day.day,
    parts[0],
    parts[1],
  );
  // Reject nonexistent local time (spring DST transitions).
  if (occurrence.year != day.year ||
      occurrence.month != day.month ||
      occurrence.day != day.day ||
      occurrence.hour != parts[0] ||
      occurrence.minute != parts[1]) {
    throw const FormatException('Scheduled time does not exist on this date');
  }
  return occurrence.toUtc();
}
