import 'package:flutter/services.dart';

import '../models/prescription_model.dart';
import 'prescription_document_save_service.dart';

typedef DocumentShareWriter = Future<DocumentShareStatus> Function({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
});

enum DocumentShareStatus { opened, completed, dismissed }

enum PrescriptionShareOutcome { completed, dismissed, unconfirmed }

class PrescriptionDocumentShareService {
  PrescriptionDocumentShareService({DocumentShareWriter? writer})
    : _writer = writer ?? _shareWithNativeBridge;

  final DocumentShareWriter _writer;

  static const int maxDocumentBytes = 10 * 1024 * 1024;

  static const MethodChannel _secureShareChannel = MethodChannel(
    'com.forhan.medimate/secure_share',
  );

  static Future<DocumentShareStatus> _shareWithNativeBridge({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    final response = await _secureShareChannel.invokeMethod<String>(
      'shareDocument',
      <String, Object>{
        'bytes': bytes,
        'fileName': fileName,
        'mimeType': mimeType,
      },
    );

    if (response != 'opened') {
      throw PlatformException(
        code: 'UNEXPECTED_SHARE_RESULT',
        message: 'Unexpected secure sharing response',
      );
    }

    // Opening the chooser is not proof of delivery.
    return DocumentShareStatus.opened;
  }

  static bool _validSignature(Uint8List bytes, String mimeType) {
    switch (mimeType) {
      case 'application/pdf':
        return bytes.length >= 5 &&
            bytes[0] == 0x25 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x44 &&
            bytes[3] == 0x46 &&
            bytes[4] == 0x2D;

      case 'image/jpeg':
        return bytes.length >= 3 &&
            bytes[0] == 0xFF &&
            bytes[1] == 0xD8 &&
            bytes[2] == 0xFF;

      case 'image/png':
        const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

        if (bytes.length < signature.length) {
          return false;
        }

        for (var i = 0; i < signature.length; i++) {
          if (bytes[i] != signature[i]) return false;
        }
        return true;

      default:
        return false;
    }
  }

  /// Invoke only after explicit user consent.
  ///
  /// Bytes must originate from authenticated document fetching.
  /// The platform sharing implementation may create a cache file.
  Future<PrescriptionShareOutcome> shareDocument(
    PrescriptionModel prescription,
    Uint8List bytes,
  ) async {
    final mimeType = prescription.mimeType.toLowerCase();

    if (prescription.fileSizeBytes <= 0 ||
        prescription.fileSizeBytes > maxDocumentBytes ||
        bytes.isEmpty ||
        bytes.length > maxDocumentBytes ||
        bytes.length != prescription.fileSizeBytes ||
        !_validSignature(bytes, mimeType)) {
      throw const FormatException('Invalid prescription document for sharing');
    }

    final fileName = PrescriptionDocumentSaveService.safeFilename(prescription);

    final status = await _writer(
      bytes: bytes,
      fileName: fileName,
      mimeType: mimeType,
    );

    return switch (status) {
      DocumentShareStatus.completed => PrescriptionShareOutcome.completed,
      DocumentShareStatus.dismissed => PrescriptionShareOutcome.dismissed,
      DocumentShareStatus.opened => PrescriptionShareOutcome.unconfirmed,
    };
  }
}
