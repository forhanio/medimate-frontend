import '../../doses/data/models/dose_schedule_model.dart';
import 'reminder_planner.dart';

/// A private, generic notification descriptor. No medicine or patient
/// information is placed in the notification text or lock-screen payload.
class DoseNotification {
  const DoseNotification({
    required this.id,
    required this.scheduleId,
    required this.whenUtc,
  });

  final int id;
  final String scheduleId;
  final DateTime whenUtc;

  String get title => 'Medication reminder';
  String get body => 'You have a scheduled dose.';

  @override
  bool operator ==(Object other) =>
      other is DoseNotification &&
      id == other.id &&
      scheduleId == other.scheduleId &&
      whenUtc == other.whenUtc;

  @override
  int get hashCode => Object.hash(id, scheduleId, whenUtc);
}

/// A declarative diff. The platform adapter is responsible for applying
/// cancellations before schedules and for persisting the last applied plan.
class NotificationSyncPlan {
  const NotificationSyncPlan({
    required this.cancelIds,
    required this.schedule,
    required this.keepCount,
  });

  final List<int> cancelIds;
  final List<DoseNotification> schedule;
  final int keepCount;
}

/// Stable positive 31-bit identifier for an occurrence.
/// The date is UTC, derived from the exact UTC instant, and not a phone-local
/// display date. Collision detection below prevents silent overwrites.
int notificationIdFor(String scheduleId, DateTime whenUtc) {
  var value = 0x811c9dc5;
  final key = '$scheduleId|${whenUtc.toUtc().toIso8601String()}';
  for (final codeUnit in key.codeUnits) {
    value ^= codeUnit;
    value = (value * 0x01000193) & 0xffffffff;
  }
  return (value & 0x7fffffff) == 0 ? 1 : (value & 0x7fffffff);
}

/// Generates a bounded notification plan using the already tested planner.
/// Caller must only pass schedules belonging to active medicines; the
/// planner independently skips inactive dose schedules.
List<DoseNotification> desiredDoseNotifications(
  Iterable<DoseScheduleModel> schedules, {
  required DateTime now,
  int daysAhead = 7,
  int maxNotifications = 32,
}) {
  if (maxNotifications < 1 || maxNotifications > 64) {
    throw ArgumentError.value(maxNotifications, 'maxNotifications');
  }
  final upcoming = planUpcomingDoses(
    schedules,
    now: now,
    daysAhead: daysAhead,
    maxResults: 200,
  );
  final seen = <int, String>{};
  final result = <DoseNotification>[];
  for (final dose in upcoming) {
    if (result.length >= maxNotifications) break;
    final id = notificationIdFor(dose.schedule.id, dose.whenUtc);
    final identity =
        '${dose.schedule.id}|${dose.whenUtc.toUtc().toIso8601String()}';
    final previous = seen[id];
    if (previous != null && previous != identity) {
      throw StateError('Notification identifier collision');
    }
    if (previous == identity) continue;
    seen[id] = identity;
    result.add(
      DoseNotification(
        id: id,
        scheduleId: dose.schedule.id,
        whenUtc: dose.whenUtc.toUtc(),
      ),
    );
  }
  return List.unmodifiable(result);
}

/// Compares desired reminders to only the app's previously tracked IDs.
/// This never cancels unrelated Android notifications.
NotificationSyncPlan diffDoseNotifications({
  required Iterable<DoseNotification> previous,
  required Iterable<DoseNotification> desired,
}) {
  final oldById = <int, DoseNotification>{};
  final newById = <int, DoseNotification>{};
  for (final entry in previous) {
    if (oldById.containsKey(entry.id)) {
      throw ArgumentError('Duplicate previous notification ID');
    }
    oldById[entry.id] = entry;
  }
  for (final entry in desired) {
    if (newById.containsKey(entry.id)) {
      throw ArgumentError('Duplicate desired notification ID');
    }
    newById[entry.id] = entry;
  }
  final toCancel = <int>[];
  final toSchedule = <DoseNotification>[];
  var keep = 0;
  for (final old in oldById.values) {
    if (newById[old.id] != old) toCancel.add(old.id);
  }
  for (final current in newById.values) {
    if (oldById[current.id] == current) {
      keep++;
    } else {
      toSchedule.add(current);
    }
  }
  toCancel.sort();
  toSchedule.sort((a, b) => a.whenUtc.compareTo(b.whenUtc));
  return NotificationSyncPlan(
    cancelIds: List.unmodifiable(toCancel),
    schedule: List.unmodifiable(toSchedule),
    keepCount: keep,
  );
}
