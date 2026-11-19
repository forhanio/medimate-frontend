import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:medimate_app/features/prescription/data/models/prescription_model.dart';
import 'package:medimate_app/features/prescription/data/services/prescription_api_service.dart';
import 'package:medimate_app/features/prescription/presentation/screens/prescription_details_screen.dart';

class MockPrescriptionApiService extends Mock
    implements PrescriptionApiService {}

void main() {
  late MockPrescriptionApiService service;

  PrescriptionModel prescription({
    String id = 'rx-1',
    String filename = 'synthetic.pdf',
  }) => PrescriptionModel(
    id: id,
    patientProfileId: 'patient-1',
    originalFilename: filename,
    mimeType: 'application/pdf',
    fileSizeBytes: 614,
    prescriptionDate: null,
    createdAt: DateTime.utc(2026, 11, 19, 10, 30),
  );

  Widget screen(String id) => MaterialApp(
    home: PrescriptionDetailsScreen(
      prescriptionId: id,
      prescriptionApiService: service,
    ),
  );

  setUp(() {
    service = MockPrescriptionApiService();
  });

  testWidgets('displays prescription metadata', (tester) async {
    when(() => service.getPrescription('rx-1'))
        .thenAnswer((_) async => prescription());

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    expect(find.text('Prescription Details'), findsOneWidget);
    expect(find.text('synthetic.pdf'), findsOneWidget);
    expect(find.text('PDF Document'), findsOneWidget);
    expect(find.text('application/pdf'), findsOneWidget);
    expect(find.text('614 bytes'), findsOneWidget);
    expect(find.text('Not specified'), findsOneWidget);

    verify(() => service.getPrescription('rx-1')).called(1);
  });

  testWidgets('shows loading indicator while request is pending', (
    tester,
  ) async {
    final pending = Completer<PrescriptionModel>();

    when(() => service.getPrescription('rx-1'))
        .thenAnswer((_) => pending.future);

    await tester.pumpWidget(screen('rx-1'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Complete the request before waiting for animations to settle.
    pending.complete(prescription());

    await tester.pumpAndSettle();

    expect(find.text('synthetic.pdf'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('shows access-safe error for HTTP 404', (tester) async {
    when(() => service.getPrescription('rx-1')).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/api/prescriptions/rx-1'),
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: '/api/prescriptions/rx-1'),
          statusCode: 404,
        ),
        type: DioExceptionType.badResponse,
      ),
    );

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    expect(find.text('Unable to load prescription'), findsOneWidget);
    expect(
      find.text('Prescription not found or access denied.'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('retries after an API failure', (tester) async {
    var attempts = 0;

    when(() => service.getPrescription('rx-1')).thenAnswer((_) async {
      attempts++;

      if (attempts == 1) {
        throw DioException(
          requestOptions: RequestOptions(path: '/api/prescriptions/rx-1'),
          type: DioExceptionType.connectionError,
        );
      }

      return prescription(filename: 'recovered.pdf');
    });

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    expect(find.text('Unable to load prescription'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('recovered.pdf'), findsOneWidget);
    expect(attempts, 2);
  });

  testWidgets('refreshes existing prescription details', (tester) async {
    var attempts = 0;

    when(() => service.getPrescription('rx-1')).thenAnswer((_) async {
      attempts++;

      return prescription(filename: attempts == 1 ? 'before.pdf' : 'after.pdf');
    });

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    expect(find.text('before.pdf'), findsOneWidget);

    await tester.tap(find.byTooltip('Refresh Details'));
    await tester.pumpAndSettle();

    expect(find.text('after.pdf'), findsOneWidget);
    expect(find.text('before.pdf'), findsNothing);
    expect(attempts, 2);
  });

  testWidgets('ignores stale response after prescription ID changes', (
    tester,
  ) async {
    final firstRequest = Completer<PrescriptionModel>();

    when(() => service.getPrescription('rx-1'))
        .thenAnswer((_) => firstRequest.future);

    when(
      () => service.getPrescription('rx-2'),
    ).thenAnswer((_) async => prescription(id: 'rx-2', filename: 'second.pdf'));

    await tester.pumpWidget(screen('rx-1'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Update the same screen widget with a different prescription ID.
    await tester.pumpWidget(screen('rx-2'));
    await tester.pumpAndSettle();

    expect(find.text('second.pdf'), findsOneWidget);

    firstRequest.complete(prescription(id: 'rx-1', filename: 'stale.pdf'));

    await tester.pumpAndSettle();

    expect(find.text('second.pdf'), findsOneWidget);
    expect(find.text('stale.pdf'), findsNothing);

    verify(() => service.getPrescription('rx-1')).called(1);
    verify(() => service.getPrescription('rx-2')).called(1);
  });
}
