import 'dart:typed_data';

import 'package:public_file_saver/public_file_saver.dart';

import '../models/prescription_model.dart';

typedef DocumentSaveWriter = Future<bool> Function({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
});

class PrescriptionDocumentSaveService {
  PrescriptionDocumentSaveService({DocumentSaveWriter? writer})
    : _writer = writer ?? _saveWithSystemDialog;

  final DocumentSaveWriter _writer;

  static const int maxDocumentBytes = 10 * 1024 * 1024;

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

  static String safeFilename(PrescriptionModel prescription) {
    final extension = switch (prescription.mimeType.toLowerCase()) {
      'application/pdf' => 'pdf',
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      _ => throw const FormatException('Unsupported document type'),
    };

    // Never reuse untrusted directories or arbitrary extensions.
    final original = prescription.originalFilename;
    final basename = original.replaceAll('\\', '/').split('/').last;
    final dot = basename.lastIndexOf('.');
    final stem = dot > 0 ? basename.substring(0, dot) : basename;

    var safeStem = stem
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');

    if (safeStem.length > 64) {
      safeStem = safeStem.substring(0, 64);
    }

    if (safeStem.isEmpty) safeStem = 'prescription';

    return '$safeStem.$extension';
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

        if (bytes.length < signature.length) return false;

        for (var i = 0; i < signature.length; i++) {
          if (bytes[i] != signature[i]) return false;
        }

        return true;

      default:
        return false;
    }
  }

  /// Call this only with authenticated document bytes.
  ///
  /// Revalidates metadata and signature before the platform save dialog.
  /// False means the save was not confirmed (cancel or failure).
  Future<bool> saveDocument(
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
      throw const FormatException('Invalid prescription document for saving');
    }

    return _writer(
      bytes: bytes,
      fileName: safeFilename(prescription),
      mimeType: mimeType,
    );
  }
}
