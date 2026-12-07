import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:medimate_app/features/patients/data/models/patient_model.dart';
import 'package:medimate_app/features/patients/data/services/patient_api_service.dart';
import 'package:medimate_app/features/prescription/data/models/prescription_model.dart';
import 'package:medimate_app/features/prescription/data/services/prescription_api_service.dart';
import 'package:medimate_app/features/prescription/presentation/screens/prescription_list_screen.dart';

class MockPatientApiService extends Mock implements PatientApiService {}

class MockPrescriptionApiService extends Mock
    implements PrescriptionApiService {}

final class FakePickedFile extends PlatformFile {
  FakePickedFile(this.name, this._bytes);

  @override
  final String name;
  final Uint8List _bytes;

  @override
  Future<int?> length() async => _bytes.length;

  @override
  int? lengthSync() => _bytes.length;

  @override
  Future<Uint8List> readAsBytes() async => _bytes;

  @override
  Stream<Uint8List> readAsByteStream() async* {
    yield _bytes;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late MockPatientApiService patients;
  late MockPrescriptionApiService prescriptions;

  PatientModel patient(String id, String name) => PatientModel(
    id: id,
    userId: 'user-1',
    displayName: name,
    relationship: 'self',
    timezone: 'Asia/Dhaka',
  );

  PrescriptionModel prescription(
    String id,
    String patientId,
    String filename, {
    int fileSize = 614,
  }) => PrescriptionModel(
    id: id,
    patientProfileId: patientId,
    originalFilename: filename,
    mimeType: 'application/pdf',
    fileSizeBytes: fileSize,
    createdAt: DateTime.utc(2026, 11, 19),
  );

  Future<void> launch(WidgetTester tester, {String? initialPatientId}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PrescriptionListScreen(
          initialPatientId: initialPatientId,
          patientApiService: patients,
          prescriptionApiService: prescriptions,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    patients = MockPatientApiService();
    prescriptions = MockPrescriptionApiService();
    registerFallbackValue(Uint8List(0));
  });

  testWidgets('confirms prescription deletion and refreshes the list', (
    tester,
  ) async {
    final record = prescription('rx-1', 'patient-1', 'synthetic.pdf');
    var deleted = false;
    when(() => patients.getPatients())
        .thenAnswer((_) async => [patient('patient-1', 'QA')]);
    when(() => prescriptions.getPrescriptions(patientId: 'patient-1'))
        .thenAnswer((_) async => deleted ? [] : [record]);
    when(() => prescriptions.getPrescription('rx-1'))
        .thenAnswer((_) async => record);
    when(() => prescriptions.deletePrescription('rx-1')).thenAnswer((_) async {
      deleted = true;
    });

    await launch(tester);
    await tester.tap(find.byKey(const ValueKey('prescription-rx-1')));
    await tester.pumpAndSettle();
    final deleteButton = find.text('Delete Prescription');
    await tester.scrollUntilVisible(deleteButton, 200);
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    verifyNever(() => prescriptions.deletePrescription('rx-1'));

    await tester.tap(deleteButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    verify(() => prescriptions.deletePrescription('rx-1')).called(1);
    expect(find.text('Prescription Details'), findsNothing);
    expect(find.byKey(const ValueKey('prescription-rx-1')), findsNothing);
  });

  testWidgets('shows prescriptions for the selected patient', (tester) async {
    when(() => patients.getPatients())
        .thenAnswer((_) async => [patient('patient-1', 'QA')]);
    when(() => prescriptions.getPrescriptions(patientId: 'patient-1'))
        .thenAnswer(
          (_) async => [prescription('rx-1', 'patient-1', 'synthetic.pdf')],
        );

    await launch(tester);

    expect(find.text('My Prescriptions'), findsOneWidget);
    expect(find.text('synthetic.pdf'), findsOneWidget);
    expect(find.textContaining('614 bytes'), findsOneWidget);

    verify(() => prescriptions.getPrescriptions(patientId: 'patient-1'))
        .called(1);
  });

  testWidgets('shows empty state when patient has no prescriptions', (
    tester,
  ) async {
    when(() => patients.getPatients())
        .thenAnswer((_) async => [patient('patient-1', 'QA')]);
    when(() => prescriptions.getPrescriptions(patientId: 'patient-1'))
        .thenAnswer((_) async => <PrescriptionModel>[]);

    await launch(tester);

    expect(find.text('No prescriptions yet'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('selects and uploads a validated prescription file', (
    tester,
  ) async {
    when(() => patients.getPatients())
        .thenAnswer((_) async => [patient('patient-1', 'QA')]);
    when(() => prescriptions.getPrescriptions(patientId: 'patient-1'))
        .thenAnswer((_) async => <PrescriptionModel>[]);
    when(
      () => prescriptions.uploadPrescription(
        patientId: 'patient-1',
        fileName: 'synthetic.pdf',
        bytes: any(named: 'bytes'),
      ),
    ).thenAnswer(
      (_) async =>
          prescription('rx-new', 'patient-1', 'synthetic.pdf', fileSize: 5),
    );

    final file = FakePickedFile(
      'synthetic.pdf',
      Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D]),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: PrescriptionListScreen(
          patientApiService: patients,
          prescriptionApiService: prescriptions,
          pickFile: () async => file,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upload prescription'));
    await tester.pumpAndSettle();

    verify(
      () => prescriptions.uploadPrescription(
        patientId: 'patient-1',
        fileName: 'synthetic.pdf',
        bytes: any(named: 'bytes'),
      ),
    ).called(1);
    expect(find.text('synthetic.pdf uploaded.'), findsOneWidget);
  });

  testWidgets('shows patient empty state without requesting prescriptions', (
    tester,
  ) async {
    when(() => patients.getPatients())
        .thenAnswer((_) async => <PatientModel>[]);

    await launch(tester);

    expect(find.text('No patients yet'), findsOneWidget);
    verifyNever(() => prescriptions.getPrescriptions(patientId: 'patient-1'));
  });

  testWidgets('switches patients and loads matching prescriptions', (
    tester,
  ) async {
    when(() => patients.getPatients()).thenAnswer(
      (_) async => [
        patient('patient-1', 'First Patient'),
        patient('patient-2', 'Second Patient'),
      ],
    );
    when(
      () => prescriptions.getPrescriptions(patientId: 'patient-1'),
    ).thenAnswer((_) async => [prescription('rx-1', 'patient-1', 'first.pdf')]);
    when(() => prescriptions.getPrescriptions(patientId: 'patient-2'))
        .thenAnswer(
          (_) async => [prescription('rx-2', 'patient-2', 'second.pdf')],
        );

    await launch(tester);

    expect(find.text('first.pdf'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Second Patient').last);
    await tester.pumpAndSettle();

    expect(find.text('second.pdf'), findsOneWidget);
    expect(find.text('first.pdf'), findsNothing);

    verify(() => prescriptions.getPrescriptions(patientId: 'patient-2'))
        .called(1);
  });

  testWidgets('shows network error and retries successfully', (tester) async {
    when(() => patients.getPatients())
        .thenAnswer((_) async => [patient('patient-1', 'QA')]);

    var requestCount = 0;

    when(() => prescriptions.getPrescriptions(patientId: 'patient-1'))
        .thenAnswer((_) async {
          requestCount++;

          if (requestCount == 1) {
            throw DioException(
              requestOptions: RequestOptions(path: '/api/prescriptions'),
              type: DioExceptionType.connectionError,
            );
          }

          return [prescription('rx-1', 'patient-1', 'recovered.pdf')];
        });

    await launch(tester);

    expect(find.text('Unable to load prescriptions'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('recovered.pdf'), findsOneWidget);
    expect(requestCount, 2);
  });

  testWidgets('ignores stale responses after patient switching', (
    tester,
  ) async {
    final firstRequest = Completer<List<PrescriptionModel>>();

    when(() => patients.getPatients()).thenAnswer(
      (_) async => [
        patient('patient-1', 'First Patient'),
        patient('patient-2', 'Second Patient'),
      ],
    );

    when(() => prescriptions.getPrescriptions(patientId: 'patient-1'))
        .thenAnswer((_) => firstRequest.future);

    when(() => prescriptions.getPrescriptions(patientId: 'patient-2'))
        .thenAnswer(
          (_) async => [prescription('rx-2', 'patient-2', 'second.pdf')],
        );

    await tester.pumpWidget(
      MaterialApp(
        home: PrescriptionListScreen(
          patientApiService: patients,
          prescriptionApiService: prescriptions,
        ),
      ),
    );

    // Pump only a few frames while the first API request is pending.
    // pumpAndSettle would time out on the active loading indicator.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    // Advance the dropdown animation without waiting for the pending API request.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Second Patient').last);
    // Advance the dropdown animation without waiting for the pending API request.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('second.pdf'), findsOneWidget);

    firstRequest.complete([prescription('rx-1', 'patient-1', 'stale.pdf')]);

    await tester.pumpAndSettle();

    expect(find.text('second.pdf'), findsOneWidget);
    expect(find.text('stale.pdf'), findsNothing);
  });

  testWidgets('opens details with the selected prescription ID', (
    tester,
  ) async {
    when(() => patients.getPatients())
        .thenAnswer((_) async => [patient('patient-1', 'QA')]);

    when(
      () => prescriptions.getPrescriptions(patientId: 'patient-1'),
    ).thenAnswer((_) async => [prescription('rx-1', 'patient-1', 'first.pdf')]);

    when(
      () => prescriptions.getPrescription('rx-1'),
    ).thenAnswer((_) async => prescription('rx-1', 'patient-1', 'first.pdf'));

    await launch(tester);

    await tester.tap(find.text('first.pdf'));
    await tester.pumpAndSettle();

    expect(find.text('Prescription Details'), findsOneWidget);
    expect(find.text('Document type'), findsOneWidget);
    expect(find.text('614 bytes'), findsOneWidget);

    verify(() => prescriptions.getPrescription('rx-1')).called(1);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('My Prescriptions'), findsOneWidget);
  });
}
