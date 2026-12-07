import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/reports/data/models/report_outcomes_model.dart';
import 'package:medimate_app/features/reports/data/services/report_export_service.dart';

ReportOutcomesModel report({String patientName = 'Test Patient'}) =>
    ReportOutcomesModel.fromJson({
      'patient_id': '11111111-1111-4111-8111-111111111111',
      'patient_name': patientName,
      'from': '2026-11-01',
      'to': '2026-11-30',
      'basis': 'RECORDED_OUTCOMES_ONLY',
      'explanation': 'Recorded outcomes only.',
      'taken': 2,
      'missed': 1,
      'skipped': 0,
      'total_recorded': 3,
      'daily': [
        {'day': '2026-11-10', 'taken': 2, 'missed': 1, 'skipped': 0},
      ],
    });

void main() {
  test(
    'Crystal export uses all month days and excludes direct identifiers',
    () async {
      final month = DateTime(2026, 11);
      String? savedName;
      String? contents;
      final service = ReportExportService(
        writer: ({required bytes, required fileName, required mimeType}) async {
          expect(mimeType, 'application/xml');
          savedName = fileName;
          contents = utf8.decode(bytes);
          return true;
        },
      );

      expect(
        await service.saveCrystal(report(patientName: 'QA <name>'), month),
        isTrue,
      );
      expect(savedName, 'medimate-adherence-2026-11.xml');
      final xml = contents!;
      expect('<DailyAdherence>'.allMatches(xml), hasLength(30));
      expect(xml, contains('<OutcomeDate>2026-11-30</OutcomeDate>'));
      expect(
        xml,
        contains('<OutcomeDate>2026-11-10</OutcomeDate>\n    <Taken>2</Taken>'),
      );
      expect(
        xml,
        contains('<OutcomeDate>2026-11-01</OutcomeDate>\n    <Taken>0</Taken>'),
      );
      expect(xml, isNot(contains('QA <name>')));
      expect(xml, isNot(contains(report().patientId)));
      expect(
        ReportExportService.crystalMonthRange(DateTime(2024, 2)).to,
        '2024-02-29',
      );
      expect(
        () => ReportExportService.toCrystalXml(report(), DateTime(2026, 10)),
        throwsFormatException,
      );
    },
  );

  test('CSV export includes the selected date range and recorded totals', () {
    final csv = ReportExportService.toCsv(report());

    expect(csv, contains('"Date range","2026-11-01 to 2026-11-30"'));
    expect(csv, contains('"2026-11-10","2","1","0","3"'));
    expect(csv, contains('"TOTAL","2","1","0","3"'));
  });

  test('CSV export quotes cells and neutralizes spreadsheet formulas', () {
    final csv = ReportExportService.toCsv(report(patientName: '=1+1'));

    expect(csv, startsWith('"Patient","\'=1+1"\r\n'));
    expect(csv, contains('"Recorded outcomes only."'));
  });

  test('save uses the system file picker with CSV bytes', () async {
    String? savedFileName;
    String? savedMimeType;
    String? savedContents;
    final service = ReportExportService(
      writer: ({required bytes, required fileName, required mimeType}) async {
        savedFileName = fileName;
        savedMimeType = mimeType;
        savedContents = utf8.decode(bytes);
        return true;
      },
    );

    final saved = await service.save(report());

    expect(saved, isTrue);
    expect(savedFileName, 'medication_report_2026-11-01_2026-11-30.csv');
    expect(savedMimeType, 'text/csv');
    expect(savedContents, contains('"TOTAL","2","1","0","3"'));
  });
}
