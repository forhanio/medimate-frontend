import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/patients/data/models/patient_model.dart';
import 'package:medimate_app/features/patients/data/services/patient_api_service.dart';
import 'package:medimate_app/features/reports/data/models/report_outcomes_model.dart';
import 'package:medimate_app/features/reports/data/services/report_api_service.dart';
import 'package:medimate_app/features/reports/data/services/report_export_service.dart';
import 'package:medimate_app/features/reports/presentation/screens/reports_screen.dart';

class FakeReportPatientApi implements PatientApiService {
  FakeReportPatientApi(this.patients);
  final List<PatientModel> patients;

  @override
  Future<List<PatientModel>> getPatients() async => patients;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeReportApiService implements ReportApiService {
  FakeReportApiService(this.report, {this.patientReports = const {}});
  final ReportOutcomesModel report;
  final Map<String, ReportOutcomesModel> patientReports;
  final requests = <String>[];

  @override
  Future<ReportOutcomesModel> getOutcomes({
    required String patientId,
    required String from,
    required String to,
  }) async {
    requests.add('$patientId:$from:$to');
    return patientReports[patientId] ?? report;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PatientModel testPatient(String id, String name) => PatientModel(
  id: id,
  userId: 'owner',
  displayName: name,
  relationship: 'SELF',
  timezone: 'Asia/Dhaka',
);

ReportOutcomesModel testReport(
  String patientId,
  String patientName, {
  ({String from, String to})? range,
}) => ReportOutcomesModel(
  patientId: patientId,
  patientName: patientName,
  from: range?.from ?? '2026-11-01',
  to: range?.to ?? '2026-11-30',
  taken: 2,
  missed: 1,
  skipped: 1,
  totalRecorded: 4,
  explanation:
      'Counts include only recorded TAKEN, MISSED and SKIPPED results.',
  daily: [
    ReportDay(
      day: range?.from ?? '2026-11-10',
      taken: 2,
      missed: 1,
      skipped: 1,
    ),
  ],
);

void main() {
  testWidgets('requests the whole selected month before saving Crystal XML', (
    tester,
  ) async {
    final range = ReportExportService.crystalMonthRange(DateTime.now());
    final patients = FakeReportPatientApi([
      testPatient('patient-1', 'QA Patient'),
    ]);
    final reports = FakeReportApiService(
      testReport('patient-1', 'QA Patient', range: range),
    );
    String? xml;
    final exporter = ReportExportService(
      writer: ({required bytes, required fileName, required mimeType}) async {
        expect(
          fileName,
          'medimate-adherence-${range.from.substring(0, 7)}.xml',
        );
        expect(mimeType, 'application/xml');
        xml = utf8.decode(bytes);
        return true;
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ReportsScreen(
          patientService: patients,
          reportService: reports,
          exportService: exporter,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final export = find.text('Export monthly Crystal XML');
    await tester.ensureVisible(export);
    await tester.tap(export);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(reports.requests, hasLength(2));
    expect(reports.requests.last, 'patient-1:${range.from}:${range.to}');
    expect(xml, contains('<OutcomeDate>${range.to}</OutcomeDate>'));
    expect(xml, isNot(contains('QA Patient')));
    expect(find.text('Report exported.'), findsOneWidget);
  });

  testWidgets('loads recorded outcomes and clearly labels the report basis', (
    tester,
  ) async {
    final patients = FakeReportPatientApi([
      testPatient('patient-1', 'QA Patient'),
    ]);
    final reports = FakeReportApiService(testReport('patient-1', 'QA Patient'));

    await tester.pumpWidget(
      MaterialApp(
        home: ReportsScreen(patientService: patients, reportService: reports),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Medication Reports'), findsOneWidget);
    expect(find.text('QA Patient · 2026-11-01 to 2026-11-30'), findsOneWidget);
    expect(find.text('2'), findsWidgets);
    expect(find.text('TOTAL RECORDED'), findsOneWidget);
    expect(find.text('4'), findsWidgets);
    expect(
      find.textContaining('This is not an adherence percentage.'),
      findsOneWidget,
    );
    expect(reports.requests, hasLength(1));
    expect(reports.requests.single, startsWith('patient-1:'));
  });

  testWidgets('shows an explicit empty state when no patients exist', (
    tester,
  ) async {
    final patients = FakeReportPatientApi(const []);
    final reports = FakeReportApiService(testReport('unused', 'Unused'));

    await tester.pumpWidget(
      MaterialApp(
        home: ReportsScreen(patientService: patients, reportService: reports),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('No patient profiles yet.'), findsOneWidget);
    expect(reports.requests, isEmpty);
  });

  testWidgets('switches patient and exports the selected report as CSV', (
    tester,
  ) async {
    final firstReport = testReport('patient-1', 'QA Patient');
    final familyReport = testReport('patient-2', 'Family Member');
    final patients = FakeReportPatientApi([
      testPatient('patient-1', 'QA Patient'),
      PatientModel(
        id: 'patient-2',
        userId: 'owner',
        displayName: 'Family Member',
        relationship: 'CHILD',
        timezone: 'Asia/Dhaka',
      ),
    ]);
    final reports = FakeReportApiService(
      firstReport,
      patientReports: {'patient-2': familyReport},
    );
    String? exportedCsv;
    String? exportedName;
    String? exportedMimeType;
    final exporter = ReportExportService(
      writer:
          ({
            required Uint8List bytes,
            required String fileName,
            required String mimeType,
          }) async {
            exportedCsv = utf8.decode(bytes);
            exportedName = fileName;
            exportedMimeType = mimeType;
            return true;
          },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ReportsScreen(
          patientService: patients,
          reportService: reports,
          exportService: exporter,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('QA Patient ·'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Family Member').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Family Member ·'), findsOneWidget);
    expect(reports.requests.last, startsWith('patient-2:'));

    await tester.tap(find.byTooltip('Export report as CSV'));
    await tester.pumpAndSettle();

    expect(exportedName, 'medication_report_2026-11-01_2026-11-30.csv');
    expect(exportedMimeType, 'text/csv');
    expect(exportedCsv, contains('"Patient","Family Member"'));
    expect(exportedCsv, contains('"TOTAL","2","1","1","4"'));
    expect(find.text('Report exported.'), findsOneWidget);
  });
}
