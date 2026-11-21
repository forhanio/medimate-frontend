import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/prescription/data/models/prescription_model.dart';
import 'package:medimate_app/features/prescription/data/services/prescription_document_share_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final pdf = Uint8List.fromList([
    0x25,
    0x50,
    0x44,
    0x46,
    0x2D,
    0x31,
    0x2E,
    0x34,
  ]);

  PrescriptionModel prescription({
    String filename = 'prescription.pdf',
    String mimeType = 'application/pdf',
    int? size,
  }) => PrescriptionModel(
    id: 'synthetic-rx',
    patientProfileId: 'synthetic-patient',
    originalFilename: filename,
    mimeType: mimeType,
    fileSizeBytes: size ?? pdf.length,
    createdAt: DateTime.utc(2026, 11, 20),
  );

  test('shares PDF with sanitized filename and correct MIME', () async {
    var calls = 0;
    String? capturedName;
    String? capturedMime;

    final service = PrescriptionDocumentShareService(
      writer:
          ({
            required bytes,
            required String fileName,
            required String mimeType,
          }) async {
            calls++;
            capturedName = fileName;
            capturedMime = mimeType;
            expect(bytes, pdf);
            return DocumentShareStatus.completed;
          },
    );

    final outcome = await service.shareDocument(
      prescription(filename: r'..\private\medical report.exe'),
      pdf,
    );

    expect(outcome, PrescriptionShareOutcome.completed);
    expect(calls, 1);
    expect(capturedName, 'medical_report.pdf');
    expect(capturedMime, 'application/pdf');
  });

  test('dismissed share does not report completion', () async {
    final service = PrescriptionDocumentShareService(
      writer: ({required bytes, required fileName, required mimeType}) async =>
          DocumentShareStatus.dismissed,
    );

    expect(
      await service.shareDocument(prescription(), pdf),
      PrescriptionShareOutcome.dismissed,
    );
  });

  test('opened share result is not treated as success', () async {
    final service = PrescriptionDocumentShareService(
      writer: ({required bytes, required fileName, required mimeType}) async =>
          DocumentShareStatus.opened,
    );

    expect(
      await service.shareDocument(prescription(), pdf),
      PrescriptionShareOutcome.unconfirmed,
    );
  });

  test('rejects invalid signature before opening share sheet', () async {
    var called = false;

    final service = PrescriptionDocumentShareService(
      writer: ({required bytes, required fileName, required mimeType}) async {
        called = true;
        return DocumentShareStatus.completed;
      },
    );

    await expectLater(
      service.shareDocument(
        prescription(),
        Uint8List.fromList(List<int>.filled(pdf.length, 0)),
      ),
      throwsFormatException,
    );

    expect(called, isFalse);
  });

  test('rejects mismatched size and oversized metadata', () async {
    final service = PrescriptionDocumentShareService();

    await expectLater(
      service.shareDocument(prescription(size: pdf.length + 1), pdf),
      throwsFormatException,
    );

    await expectLater(
      service.shareDocument(
        prescription(
          size: PrescriptionDocumentShareService.maxDocumentBytes + 1,
        ),
        pdf,
      ),
      throwsFormatException,
    );
  });

  test('rejects unsupported MIME', () async {
    final service = PrescriptionDocumentShareService();

    await expectLater(
      service.shareDocument(prescription(mimeType: 'text/html'), pdf),
      throwsFormatException,
    );
  });

  test('accepts PNG with MIME-consistent filename', () async {
    final png = Uint8List.fromList([
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
    ]);
    String? name;

    final service = PrescriptionDocumentShareService(
      writer:
          ({
            required bytes,
            required String fileName,
            required mimeType,
          }) async {
            name = fileName;
            return DocumentShareStatus.completed;
          },
    );

    final outcome = await service.shareDocument(
      prescription(
        filename: 'photo.jpg',
        mimeType: 'image/png',
        size: png.length,
      ),
      png,
    );

    expect(outcome, PrescriptionShareOutcome.completed);
    expect(name, 'photo.png');
  });

  test('native channel sends validated document bytes', () async {
    const channel = MethodChannel('com.forhan.medimate/secure_share');

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    var calls = 0;

    messenger.setMockMethodCallHandler(channel, (call) async {
      calls++;

      expect(call.method, 'shareDocument');

      final arguments = call.arguments as Map;

      expect(arguments['bytes'], orderedEquals(pdf));
      expect(arguments['mimeType'], 'application/pdf');
      expect(arguments['fileName'], 'prescription.pdf');

      return 'opened';
    });

    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    final service = PrescriptionDocumentShareService();

    final outcome = await service.shareDocument(prescription(), pdf);

    expect(calls, 1);
    expect(outcome, PrescriptionShareOutcome.unconfirmed);
  });

  test('native channel rejects unexpected response', () async {
    const channel = MethodChannel('com.forhan.medimate/secure_share');

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    messenger.setMockMethodCallHandler(channel, (call) async => 'unexpected');

    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    final service = PrescriptionDocumentShareService();

    await expectLater(
      service.shareDocument(prescription(), pdf),
      throwsA(
        isA<PlatformException>().having(
          (exception) => exception.code,
          'code',
          'UNEXPECTED_SHARE_RESULT',
        ),
      ),
    );
  });

  test('native platform error is propagated', () async {
    const channel = MethodChannel('com.forhan.medimate/secure_share');

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(
        code: 'SHARE_FAILED',
        message: 'Synthetic native failure',
      );
    });

    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    final service = PrescriptionDocumentShareService();

    await expectLater(
      service.shareDocument(prescription(), pdf),
      throwsA(
        isA<PlatformException>().having(
          (exception) => exception.code,
          'code',
          'SHARE_FAILED',
        ),
      ),
    );
  });
}
