import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/doses/data/models/dose_log_model.dart';
import 'package:medimate_app/features/doses/data/models/dose_schedule_model.dart';
import 'package:medimate_app/features/doses/domain/dose_occurrence.dart';

const medicineId = '123e4567-e89b-42d3-a456-426614174001';
const scheduleId = '123e4567-e89b-42d3-a456-426614174002';

Map<String, dynamic> scheduleJson({String frequency = 'DAILY'}) => {
  'id': scheduleId,
  'medicine_id': medicineId,
  'dose_amount': '1.500',
  'dose_unit': 'tablet',
  'scheduled_time': '08:00:00',
  'timezone': 'Asia/Dhaka',
  'frequency_type': frequency,
  'days_of_week': frequency == 'WEEKLY' ? [1, 3] : null,
  'start_date': '2030-01-01',
  'end_date': null,
  'is_active': true,
};

void main() {
  test('parses numeric dose and minute display', () {
    final s = DoseScheduleModel.fromJson(scheduleJson());
    expect(s.doseAmount, 1.5);
    expect(s.timeHHmm, '08:00');
    expect(s.daysOfWeek, isNull);
  });

  test('create payload sends medicine id and null weekdays for daily', () {
    const input = DoseScheduleInput(
      medicineId: medicineId,
      doseAmount: 1,
      doseUnit: 'tablet',
      scheduledTime: '08:00',
      timezone: 'Asia/Dhaka',
      frequencyType: 'DAILY',
      daysOfWeek: null,
      startDate: '2030-01-01',
    );
    expect(input.toCreateJson()['medicine_id'], medicineId);
    expect(input.toUpdateJson().containsKey('medicine_id'), false);
    expect(input.toCreateJson()['days_of_week'], isNull);
  });

  test('converts schedule occurrence to exact UTC and respects weekday', () {
    final schedule = DoseScheduleModel.fromJson(
      scheduleJson(frequency: 'WEEKLY'),
    );
    final occurrence = scheduledOccurrenceUtc(schedule, DateTime(2030, 1, 2));
    expect(doseOccurrenceUtc(occurrence), '2030-01-02T02:00:00.000Z');
    expect(
      () => scheduledOccurrenceUtc(schedule, DateTime(2030, 1, 3)),
      throwsFormatException,
    );
  });

  test('rejects date before schedule starts', () {
    final schedule = DoseScheduleModel.fromJson(scheduleJson());
    expect(
      () => scheduledOccurrenceUtc(schedule, DateTime(2029, 12, 31)),
      throwsFormatException,
    );
  });

  test('dose logs parse timestamp and strict outcome', () {
    final result = DoseLogModel.fromJson({
      'id': scheduleId,
      'dose_schedule_id': scheduleId,
      'scheduled_for': '2030-01-02T02:00:00.000Z',
      'status': 'TAKEN',
      'taken_at': '2030-01-02T02:01:00.000Z',
    });
    expect(result.status, 'TAKEN');
    expect(result.takenAt, isNotNull);
    expect(doseOccurrenceUtc(result.scheduledFor), '2030-01-02T02:00:00.000Z');
  });
}
