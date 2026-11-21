import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:medimate_app/features/prescription/data/models/prescription_model.dart';
import 'package:medimate_app/features/prescription/data/services/prescription_api_service.dart';
import 'package:medimate_app/features/prescription/data/services/prescription_document_save_service.dart';
import 'package:medimate_app/features/prescription/data/services/prescription_document_share_service.dart';
import 'package:medimate_app/features/prescription/presentation/screens/prescription_details_screen.dart';

class MockPrescriptionApiService extends Mock
    implements PrescriptionApiService {}

class MockPrescriptionDocumentSaveService extends Mock
    implements PrescriptionDocumentSaveService {}

class MockPrescriptionDocumentShareService extends Mock
    implements PrescriptionDocumentShareService {}

void main() {
  late MockPrescriptionApiService service;
  late MockPrescriptionDocumentSaveService saveService;
  late MockPrescriptionDocumentShareService shareService;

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
      documentSaveService: saveService,
      documentShareService: shareService,
    ),
  );

  setUpAll(() {
    // Required by mocktail when using any<PrescriptionModel>().
    registerFallbackValue(prescription());

    // Required when matching Uint8List arguments in Share Service mocks.
    registerFallbackValue(Uint8List(0));
  });

  setUp(() {
    service = MockPrescriptionApiService();
    saveService = MockPrescriptionDocumentSaveService();
    shareService = MockPrescriptionDocumentShareService();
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

  testWidgets('opens validated image document and returns to details', (
    tester,
  ) async {
    final image = Uint8List.fromList([
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
    ]);

    final metadata = PrescriptionModel(
      id: 'rx-1',
      patientProfileId: 'patient-1',
      originalFilename: 'synthetic.png',
      mimeType: 'image/png',
      fileSizeBytes: image.length,
      createdAt: DateTime.utc(2026, 11, 20),
    );

    when(() => service.getPrescription('rx-1'))
        .thenAnswer((_) async => metadata);

    when(() => service.getPrescriptionFile(metadata))
        .thenAnswer((_) async => image);

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    expect(find.text('View Document'), findsOneWidget);

    await tester.ensureVisible(find.text('View Document'));
    await tester.tap(find.text('View Document'));
    await tester.pumpAndSettle();

    expect(find.text('Prescription Document'), findsOneWidget);

    expect(
      find.byKey(const ValueKey('prescription-image-viewer')),
      findsOneWidget,
    );

    verify(() => service.getPrescriptionFile(metadata)).called(1);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Prescription Details'), findsOneWidget);
  });

  testWidgets('shows safe document error and retries', (tester) async {
    final metadata = prescription();

    when(() => service.getPrescription('rx-1'))
        .thenAnswer((_) async => metadata);

    var attempts = 0;

    when(() => service.getPrescriptionFile(metadata)).thenAnswer((_) async {
      attempts++;
      throw DioException(
        requestOptions: RequestOptions(path: '/file'),
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: '/file'),
          statusCode: 503,
        ),
        type: DioExceptionType.badResponse,
      );
    });

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('View Document'));
    await tester.tap(find.text('View Document'));
    await tester.pumpAndSettle();

    // The error is below the action buttons in a lazy ListView.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('prescription-document-error')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Service unavailable. Please retry.'), findsOneWidget);

    expect(find.text('Retry Document'), findsOneWidget);

    // Scroll until the retry button is inside the test viewport.
    // ensureVisible alone did not make its center hittable.
    await tester.scrollUntilVisible(
      find.text('Retry Document'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Retry Document'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    // The error is below the action buttons in a lazy ListView.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('prescription-document-error')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Service unavailable. Please retry.'), findsOneWidget);
  });

  testWidgets('disables document button during download', (tester) async {
    final metadata = prescription();
    final pending = Completer<Uint8List>();

    when(() => service.getPrescription('rx-1'))
        .thenAnswer((_) async => metadata);

    when(() => service.getPrescriptionFile(metadata))
        .thenAnswer((_) => pending.future);

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('View Document'));
    await tester.tap(find.text('View Document'));
    await tester.pump();

    final button = tester.widget<FilledButton>(
      find.byKey(const ValueKey('view-prescription-document')),
    );

    expect(button.onPressed, isNull);
    // Build the loading indicator inside the lazy ListView.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('prescription-document-loading')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();

    expect(
      find.byKey(const ValueKey('prescription-document-loading')),
      findsOneWidget,
    );

    // Complete pending request before pumpAndSettle.
    pending.completeError(
      const FormatException('invalid synthetic test bytes'),
    );

    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('prescription-document-error')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Document validation failed. Please retry.'),
      findsOneWidget,
    );
  });

  testWidgets('saves document using injected save service', (tester) async {
    final metadata = prescription();
    final bytes = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D]);

    when(() => service.getPrescription('rx-1'))
        .thenAnswer((_) async => metadata);
    when(() => service.getPrescriptionFile(metadata))
        .thenAnswer((_) async => bytes);
    when(() => saveService.saveDocument(metadata, bytes))
        .thenAnswer((_) async => true);

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Save Document'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Document'));
    await tester.pumpAndSettle();

    expect(find.text('Document saved to selected location.'), findsOneWidget);
    verify(() => service.getPrescriptionFile(metadata)).called(1);
    verify(() => saveService.saveDocument(metadata, bytes)).called(1);
  });

  testWidgets('does not report success when save is not confirmed', (
    tester,
  ) async {
    final metadata = prescription();
    final bytes = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D]);

    when(() => service.getPrescription('rx-1'))
        .thenAnswer((_) async => metadata);
    when(() => service.getPrescriptionFile(metadata))
        .thenAnswer((_) async => bytes);
    when(() => saveService.saveDocument(metadata, bytes))
        .thenAnswer((_) async => false);

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Save Document'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Document'));
    await tester.pumpAndSettle();

    expect(find.text('Document was not saved.'), findsOneWidget);
    expect(find.text('Document saved to selected location.'), findsNothing);
  });

  testWidgets('disables document actions during save download', (tester) async {
    final metadata = prescription();
    final pending = Completer<Uint8List>();

    when(() => service.getPrescription('rx-1'))
        .thenAnswer((_) async => metadata);
    when(() => service.getPrescriptionFile(metadata))
        .thenAnswer((_) => pending.future);

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Save Document'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Document'));
    await tester.pump();

    final saveButton = tester.widget<OutlinedButton>(
      find.byKey(const ValueKey('save-prescription-document')),
    );
    final viewButton = tester.widget<FilledButton>(
      find.byKey(const ValueKey('view-prescription-document')),
    );

    expect(saveButton.onPressed, isNull);
    expect(viewButton.onPressed, isNull);
    expect(
      find.byKey(const ValueKey('prescription-save-loading')),
      findsOneWidget,
    );

    pending.completeError(const FormatException('synthetic invalid bytes'));
    await tester.pumpAndSettle();

    expect(
      find.text('Document validation failed. Please retry.'),
      findsOneWidget,
    );
  });

  testWidgets('ignores old save result after prescription switches', (
    tester,
  ) async {
    final first = prescription();
    final second = prescription(id: 'rx-2', filename: 'second.pdf');
    final bytes = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D]);
    final pending = Completer<bool>();

    when(() => service.getPrescription('rx-1')).thenAnswer((_) async => first);
    when(() => service.getPrescription('rx-2')).thenAnswer((_) async => second);
    when(() => service.getPrescriptionFile(first))
        .thenAnswer((_) async => bytes);
    when(() => saveService.saveDocument(first, bytes))
        .thenAnswer((_) => pending.future);

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Save Document'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Document'));
    await tester.pump();

    await tester.pumpWidget(screen('rx-2'));
    await tester.pumpAndSettle();

    pending.complete(true);
    await tester.pumpAndSettle();

    expect(find.text('second.pdf'), findsOneWidget);
    expect(find.text('Document saved to selected location.'), findsNothing);
  });

  testWidgets('requires consent before sharing document', (tester) async {
    final metadata = prescription();

    when(() => service.getPrescription('rx-1'))
        .thenAnswer((_) async => metadata);

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('share-prescription-document')),
      150,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.byKey(const ValueKey('share-prescription-document')));

    // The loading indicator animates while the dialog is open.
    // Advance the dialog transition without waiting for it to settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Share prescription?'), findsOneWidget);
    expect(find.text('Continue to Share'), findsOneWidget);

    // No authenticated file request before consent.
    verifyNever(() => service.getPrescriptionFile(any()));

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    verifyNever(() => service.getPrescriptionFile(any()));
    verifyNever(() => shareService.shareDocument(any(), any()));
    expect(find.text('Share prescription?'), findsNothing);
  });

  testWidgets('shares after consent and reports platform outcome', (
    tester,
  ) async {
    final metadata = prescription();
    final bytes = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D]);

    when(() => service.getPrescription('rx-1'))
        .thenAnswer((_) async => metadata);
    when(() => service.getPrescriptionFile(metadata))
        .thenAnswer((_) async => bytes);
    when(() => shareService.shareDocument(metadata, bytes))
        .thenAnswer((_) async => PrescriptionShareOutcome.completed);

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('share-prescription-document')),
      150,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.byKey(const ValueKey('share-prescription-document')));

    // The loading indicator animates while the dialog is open.
    // Advance the dialog transition without waiting for it to settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    verifyNever(() => service.getPrescriptionFile(any()));

    await tester.tap(find.text('Continue to Share'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('prescription-share-message')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Share sheet reported completion.'), findsOneWidget);

    verify(() => service.getPrescriptionFile(metadata)).called(1);
    verify(() => shareService.shareDocument(metadata, bytes)).called(1);
  });

  testWidgets('does not report success for dismissed share', (tester) async {
    final metadata = prescription();
    final bytes = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D]);

    when(() => service.getPrescription('rx-1'))
        .thenAnswer((_) async => metadata);
    when(() => service.getPrescriptionFile(metadata))
        .thenAnswer((_) async => bytes);
    when(() => shareService.shareDocument(metadata, bytes))
        .thenAnswer((_) async => PrescriptionShareOutcome.dismissed);

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('share-prescription-document')),
      150,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.byKey(const ValueKey('share-prescription-document')));

    // The loading indicator animates while the dialog is open.
    // Advance the dialog transition without waiting for it to settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('Continue to Share'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('prescription-share-message')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Sharing was cancelled.'), findsOneWidget);
    expect(find.text('Share sheet reported completion.'), findsNothing);
  });

  testWidgets('disables document actions during share download', (
    tester,
  ) async {
    final metadata = prescription();
    final pending = Completer<Uint8List>();

    when(() => service.getPrescription('rx-1'))
        .thenAnswer((_) async => metadata);
    when(() => service.getPrescriptionFile(metadata))
        .thenAnswer((_) => pending.future);

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('share-prescription-document')),
      150,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.byKey(const ValueKey('share-prescription-document')));

    // The loading indicator animates while the dialog is open.
    // Advance the dialog transition without waiting for it to settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('Continue to Share'));
    await tester.pump();

    final share = tester.widget<OutlinedButton>(
      find.byKey(const ValueKey('share-prescription-document')),
    );
    expect(share.onPressed, isNull);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('save-prescription-document')),
      -100,
      scrollable: find.byType(Scrollable).first,
    );

    final save = tester.widget<OutlinedButton>(
      find.byKey(const ValueKey('save-prescription-document')),
    );
    expect(save.onPressed, isNull);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('view-prescription-document')),
      -100,
      scrollable: find.byType(Scrollable).first,
    );

    final view = tester.widget<FilledButton>(
      find.byKey(const ValueKey('view-prescription-document')),
    );
    expect(view.onPressed, isNull);

    pending.completeError(const FormatException('synthetic invalid bytes'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('prescription-share-message')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Document validation failed. Please retry.'),
      findsOneWidget,
    );

    verifyNever(() => shareService.shareDocument(metadata, any()));
  });

  testWidgets('ignores stale share result after prescription switch', (
    tester,
  ) async {
    final first = prescription();
    final second = prescription(id: 'rx-2', filename: 'second.pdf');
    final bytes = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D]);
    final pending = Completer<PrescriptionShareOutcome>();

    when(() => service.getPrescription('rx-1')).thenAnswer((_) async => first);
    when(() => service.getPrescription('rx-2')).thenAnswer((_) async => second);
    when(() => service.getPrescriptionFile(first))
        .thenAnswer((_) async => bytes);
    when(() => shareService.shareDocument(first, bytes))
        .thenAnswer((_) => pending.future);

    await tester.pumpWidget(screen('rx-1'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('share-prescription-document')),
      150,
      scrollable: find.byType(Scrollable).first,
    );

    await tester.tap(find.byKey(const ValueKey('share-prescription-document')));

    // The loading indicator animates while the dialog is open.
    // Advance the dialog transition without waiting for it to settle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('Continue to Share'));
    await tester.pump();

    await tester.pumpWidget(screen('rx-2'));
    await tester.pumpAndSettle();

    pending.complete(PrescriptionShareOutcome.completed);
    await tester.pumpAndSettle();

    expect(find.text('second.pdf'), findsOneWidget);
    expect(find.text('Share sheet reported completion.'), findsNothing);
  });
}
