import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/reports/data/models/report_outcomes_model.dart';

Map<String, dynamic> sample() => {
  'patient_id': '11111111-1111-4111-8111-111111111111',
  'patient_name': 'Test Patient',
  'from': '2026-11-01',
  'to': '2026-11-30',
  'basis': 'RECORDED_OUTCOMES_ONLY',
  'explanation': 'Only explicitly recorded outcomes are counted.',
  'taken': 2,
  'missed': 1,
  'skipped': 0,
  'total_recorded': 3,
  'daily': [
    {'day': '2026-11-10', 'taken': 2, 'missed': 1, 'skipped': 0},
  ],
};

void main() {
  test('parses recorded-only summary and daily counts', () {
    final model = ReportOutcomesModel.fromJson(sample());
    expect(model.taken, 2);
    expect(model.totalRecorded, 3);
    expect(model.daily.single.total, 3);
  });
  test('rejects unsupported adherence basis', () {
    final value = sample()..['basis'] = 'ADHERENCE';
    expect(() => ReportOutcomesModel.fromJson(value), throwsFormatException);
  });
  test('rejects inconsistent totals', () {
    final value = sample()..['total_recorded'] = 9;
    expect(() => ReportOutcomesModel.fromJson(value), throwsFormatException);
  });
  test('rejects invalid calendar dates', () {
    final value = sample()..['from'] = '2026-02-30';
    expect(() => ReportOutcomesModel.fromJson(value), throwsFormatException);
  });
  test('rejects daily totals inconsistent with summary', () {
    final value = sample()..['daily'] = <Map<String, dynamic>>[];
    expect(() => ReportOutcomesModel.fromJson(value), throwsFormatException);
  });
}
