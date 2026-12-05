import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/doses/data/models/dose_schedule_model.dart';
import 'package:medimate_app/features/reminders/domain/reminder_planner.dart';

DoseScheduleModel schedule({
  String id = 'dose-1',
  String time = '08:00:00',
  String zone = 'Asia/Dhaka',
  String frequency = 'DAILY',
  List<int>? days,
  String start = '2026-11-01',
  String? end,
  bool active = true,
}) => DoseScheduleModel(
  id: id,
  medicineId: 'medicine-1',
  doseAmount: 1,
  doseUnit: 'tablet',
  scheduledTime: time,
  timezone: zone,
  frequencyType: frequency,
  daysOfWeek: days,
  startDate: start,
  endDate: end,
  isActive: active,
);

void main() {
  test('daily Dhaka schedule converts to exact UTC time', () {
    final next = planUpcomingDoses(
      [schedule()],
      now: DateTime.utc(2026, 11, 25, 1),
      daysAhead: 2,
    );
    expect(next.first.whenUtc, DateTime.utc(2026, 11, 25, 2));
    expect(next.length, 2);
  });

  test('elapsed occurrence is skipped', () {
    final next = planUpcomingDoses(
      [schedule()],
      now: DateTime.utc(2026, 11, 25, 3),
      daysAhead: 2,
    );
    expect(next.first.whenUtc, DateTime.utc(2026, 11, 26, 2));
  });

  test('inactive schedules never generate previews', () {
    expect(
      planUpcomingDoses([
        schedule(active: false),
      ], now: DateTime.utc(2026, 11, 25)),
      isEmpty,
    );
  });

  test('future start date is respected', () {
    final next = planUpcomingDoses([
      schedule(start: '2026-11-27'),
    ], now: DateTime.utc(2026, 11, 25));
    expect(next.first.whenUtc, DateTime.utc(2026, 11, 27, 2));
  });

  test('end date is inclusive', () {
    final next = planUpcomingDoses([
      schedule(end: '2026-11-25'),
    ], now: DateTime.utc(2026, 11, 25));
    expect(next, hasLength(1));
  });

  test('weekly selected weekday only', () {
    final next = planUpcomingDoses([
      schedule(frequency: 'WEEKLY', days: [5]),
    ], now: DateTime.utc(2026, 11, 25));
    expect(next, hasLength(1));
    expect(next.single.whenUtc, DateTime.utc(2026, 11, 27, 2));
  });

  test('local timezone day is used near UTC midnight', () {
    final next = planUpcomingDoses(
      [schedule(time: '01:00:00')],
      now: DateTime.utc(2026, 11, 24, 18),
      daysAhead: 1,
    );
    expect(next, hasLength(1));
    expect(next.single.whenUtc, DateTime.utc(2026, 11, 24, 19));
  });

  test('results are sorted across schedules and limited', () {
    final next = planUpcomingDoses(
      [
        schedule(id: 'late', time: '14:00:00'),
        schedule(id: 'early', time: '08:00:00'),
      ],
      now: DateTime.utc(2026, 11, 25),
      maxResults: 2,
    );
    expect(next.map((e) => e.schedule.id).toList(), ['early', 'late']);
  });

  test('DST nonexistent local time is skipped', () {
    final next = planUpcomingDoses([
      schedule(
        zone: 'America/New_York',
        time: '02:30:00',
        start: '2027-03-14',
        end: '2027-03-14',
      ),
    ], now: DateTime.utc(2027, 3, 14));
    expect(next, isEmpty);
  });

  test('invalid planner limits are rejected', () {
    expect(
      () => planUpcomingDoses(
        [schedule()],
        now: DateTime.utc(2026, 11, 25),
        daysAhead: 0,
      ),
      throwsArgumentError,
    );
  });
}
