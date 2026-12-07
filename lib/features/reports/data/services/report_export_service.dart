import 'dart:convert';
import 'dart:typed_data';

import 'package:public_file_saver/public_file_saver.dart';

import '../models/report_outcomes_model.dart';

typedef ReportSaveWriter = Future<bool> Function({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
});

class ReportExportService {
  ReportExportService({ReportSaveWriter? writer})
    : _writer = writer ?? _saveWithSystemDialog;

  final ReportSaveWriter _writer;

  static Future<bool> _saveWithSystemDialog({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    final result = await PublicFileSaver().save(
      bytes: bytes,
      fileName: fileName,
      mimeType: mimeType,
      useDialog: true,
    );
    return result?.isSuccess == true;
  }

  static String _cell(String value) {
    final safeValue = RegExp(r'^[\t\r ]*[=+\-@]').hasMatch(value)
        ? "'$value"
        : value;
    return '"${safeValue.replaceAll('"', '""')}"';
  }

  static String toCsv(ReportOutcomesModel report) {
    final rows = <List<String>>[
      ['Patient', report.patientName],
      ['Date range', '${report.from} to ${report.to}'],
      ['Basis', report.explanation],
      [],
      ['Date', 'Taken', 'Missed', 'Skipped', 'Total'],
      for (final day in report.daily)
        [
          day.day,
          '${day.taken}',
          '${day.missed}',
          '${day.skipped}',
          '${day.total}',
        ],
      [
        'TOTAL',
        '${report.taken}',
        '${report.missed}',
        '${report.skipped}',
        '${report.totalRecorded}',
      ],
    ];
    return '${rows.map((row) => row.map(_cell).join(',')).join('\r\n')}\r\n';
  }

  Future<bool> save(ReportOutcomesModel report) {
    return _writer(
      bytes: Uint8List.fromList(utf8.encode(toCsv(report))),
      fileName: 'medication_report_${report.from}_${report.to}.csv',
      mimeType: 'text/csv',
    );
  }

  static ({String from, String to}) crystalMonthRange(DateTime month) {
    final start = DateTime.utc(month.year, month.month);
    final end = DateTime.utc(month.year, month.month + 1, 0);
    return (from: _xmlDate(start), to: _xmlDate(end));
  }

  static String _xmlDate(DateTime day) =>
      day.toIso8601String().substring(0, 10);

  /// Match MediMateAdherence.xsd and omit patient names and identifiers.
  static String toCrystalXml(ReportOutcomesModel report, DateTime month) {
    final range = crystalMonthRange(month);
    if (report.from != range.from || report.to != range.to) {
      throw const FormatException(
        'The data does not cover the selected month.',
      );
    }
    final byDay = <String, ReportDay>{
      for (final row in report.daily) row.day: row,
    };
    if (byDay.length != report.daily.length ||
        byDay.keys.any((day) {
          final parsed = DateTime.tryParse('${day}T00:00:00Z');
          return parsed == null ||
              _xmlDate(parsed) != day ||
              day.compareTo(range.from) < 0 ||
              day.compareTo(range.to) > 0;
        })) {
      throw const FormatException('Invalid monthly report dates.');
    }
    final monthLabel = range.from.substring(0, 7);
    final days = DateTime.utc(month.year, month.month + 1, 0).day;
    final xml = StringBuffer('<?xml version="1.0" encoding="UTF-8"?>\n')
      ..writeln('<MediMateAdherence>');
    for (var number = 1; number <= days; number++) {
      final date = _xmlDate(DateTime.utc(month.year, month.month, number));
      final row = byDay[date];
      final taken = row?.taken ?? 0;
      final missed = row?.missed ?? 0;
      final skipped = row?.skipped ?? 0;
      if ([
        taken,
        missed,
        skipped,
      ].any((count) => count < 0 || count > 2147483647)) {
        throw const FormatException('Invalid monthly report count.');
      }
      xml.writeln(
        '  <DailyAdherence>\n'
        '    <ReportMonth>$monthLabel</ReportMonth>\n'
        '    <OutcomeDate>$date</OutcomeDate>\n'
        '    <Taken>$taken</Taken>\n'
        '    <Missed>$missed</Missed>\n'
        '    <Skipped>$skipped</Skipped>\n'
        '  </DailyAdherence>',
      );
    }
    return (xml..writeln('</MediMateAdherence>')).toString();
  }

  Future<bool> saveCrystal(ReportOutcomesModel report, DateTime month) {
    final label = crystalMonthRange(month).from.substring(0, 7);
    return _writer(
      bytes: Uint8List.fromList(utf8.encode(toCrystalXml(report, month))),
      fileName: 'medimate-adherence-$label.xml',
      mimeType: 'application/xml',
    );
  }
}
