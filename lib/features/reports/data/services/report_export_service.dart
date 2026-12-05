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
}
