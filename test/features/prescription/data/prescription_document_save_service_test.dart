import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/prescription/data/models/prescription_model.dart';
import 'package:medimate_app/features/prescription/data/services/prescription_document_save_service.dart';

void main() {
  final pdfBytes = Uint8List.fromList([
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
    id: 'rx-test',
    patientProfileId: 'patient-test',
    originalFilename: filename,
    mimeType: mimeType,
    fileSizeBytes: size ?? pdfBytes.length,
    createdAt: DateTime.utc(2026, 11, 20),
  );

  test('uses sanitized filename and correct MIME in save dialog', () async {
    var calls = 0;
    String? capturedFileName;
    String? mime;

    final saver = PrescriptionDocumentSaveService(
      writer:
          ({
            required bytes,
            required String fileName,
            required String mimeType,
          }) async {
            calls++;
            capturedFileName = fileName;
            mime = mimeType;
            expect(bytes, pdfBytes);
            return true;
          },
    );

    final result = await saver.saveDocument(
      prescription(filename: r'..\private\medical report.exe'),
      pdfBytes,
    );

    expect(result, isTrue);
    expect(calls, 1);
    expect(mime, 'application/pdf');
    expect(capturedFileName, 'medical_report.pdf');
  });

  test('does not claim success when save is cancelled', () async {
    final saver = PrescriptionDocumentSaveService(
      writer: ({required bytes, required fileName, required mimeType}) async =>
          false,
    );

    expect(await saver.saveDocument(prescription(), pdfBytes), isFalse);
  });

  test('rejects mismatched document size before saving', () async {
    var called = false;

    final saver = PrescriptionDocumentSaveService(
      writer: ({required bytes, required fileName, required mimeType}) async {
        called = true;
        return true;
      },
    );

    await expectLater(
      saver.saveDocument(prescription(size: pdfBytes.length + 1), pdfBytes),
      throwsFormatException,
    );

    expect(called, isFalse);
  });

  test('rejects unsupported MIME before saving', () async {
    final saver = PrescriptionDocumentSaveService();

    await expectLater(
      saver.saveDocument(prescription(mimeType: 'text/html'), pdfBytes),
      throwsFormatException,
    );
  });

  test('rejects invalid PDF signature', () async {
    final saver = PrescriptionDocumentSaveService();

    final invalid = Uint8List.fromList(List<int>.filled(pdfBytes.length, 0));

    await expectLater(
      saver.saveDocument(prescription(), invalid),
      throwsFormatException,
    );
  });

  test('accepts valid PNG signature', () async {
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

    String? savedName;

    final saver = PrescriptionDocumentSaveService(
      writer:
          ({
            required bytes,
            required String fileName,
            required mimeType,
          }) async {
            savedName = fileName;
            return true;
          },
    );

    final result = await saver.saveDocument(
      prescription(
        filename: 'scan.jpeg',
        mimeType: 'image/png',
        size: png.length,
      ),
      png,
    );

    expect(result, isTrue);
    expect(savedName, 'scan.png');
  });
}
