import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/doses/data/models/dose_schedule_model.dart';
import 'package:medimate_app/features/reminders/domain/notification_sync_plan.dart';

DoseScheduleModel schedule({
  String id = 'schedule-1',
  bool active = true,
  String frequency = 'DAILY',
  List<int>? weekdays,
  String start = '2026-11-01',
  String? end,
}) => DoseScheduleModel(
  id: id,
  medicineId: 'medicine-1',
  doseAmount: 1,
  doseUnit: 'tablet',
  scheduledTime: '08:00:00',
  timezone: 'Asia/Dhaka',
  frequencyType: frequency,
  daysOfWeek: weekdays,
  startDate: start,
  endDate: end,
  isActive: active,
);

void main() {
  final now = DateTime.utc(2026, 11, 25);

  test('stable occurrence IDs across runs', () {
    final first = desiredDoseNotifications([schedule()], now: now);
    final second = desiredDoseNotifications([schedule()], now: now);
    expect(first, second);
    expect(first.first.id, greaterThan(0));
    expect(first.first.whenUtc, DateTime.utc(2026, 11, 25, 2));
  });

  test('inactive schedule never creates notifications', () {
    expect(
      desiredDoseNotifications([schedule(active: false)], now: now),
      isEmpty,
    );
  });

  test('weekly restrictions and end date are respected', () {
    final list = desiredDoseNotifications([
      schedule(frequency: 'WEEKLY', weekdays: [5], end: '2026-11-28'),
    ], now: now);
    expect(list, hasLength(1));
    expect(list.single.whenUtc, DateTime.utc(2026, 11, 27, 2));
  });

  test('bounded notifications do not exceed Android adapter budget', () {
    final list = desiredDoseNotifications(
      [schedule()],
      now: now,
      maxNotifications: 2,
    );
    expect(list, hasLength(2));
    expect(
      () => desiredDoseNotifications(
        [schedule()],
        now: now,
        maxNotifications: 65,
      ),
      throwsArgumentError,
    );
  });

  test('unchanged plan requires no platform operations', () {
    final entries = desiredDoseNotifications([schedule()], now: now);
    final plan = diffDoseNotifications(previous: entries, desired: entries);
    expect(plan.cancelIds, isEmpty);
    expect(plan.schedule, isEmpty);
    expect(plan.keepCount, entries.length);
  });

  test('schedule deactivation cancels only previously tracked IDs', () {
    final previous = desiredDoseNotifications([schedule()], now: now);
    final desired = desiredDoseNotifications([
      schedule(active: false),
    ], now: now);
    final plan = diffDoseNotifications(previous: previous, desired: desired);
    expect(plan.cancelIds, previous.map((e) => e.id).toList()..sort());
    expect(plan.schedule, isEmpty);
  });

  test('schedule changes cancel old and create new instances', () {
    final previous = desiredDoseNotifications([schedule(id: 'old')], now: now);
    final desired = desiredDoseNotifications([schedule(id: 'new')], now: now);
    final plan = diffDoseNotifications(previous: previous, desired: desired);
    expect(plan.cancelIds, hasLength(previous.length));
    expect(plan.schedule, hasLength(desired.length));
  });

  test(
    'privacy-preserving notification content contains no medicine names',
    () {
      final item = desiredDoseNotifications([schedule()], now: now).first;
      expect(item.title, 'Medication reminder');
      expect(item.body, 'You have a scheduled dose.');
      expect(item.title, isNot(contains('medicine-1')));
    },
  );

  test('rejects duplicate IDs instead of silently overwriting', () {
    final original = desiredDoseNotifications([schedule()], now: now).first;
    expect(
      () => diffDoseNotifications(
        previous: [original, original],
        desired: const [],
      ),
      throwsArgumentError,
    );
  });
}
