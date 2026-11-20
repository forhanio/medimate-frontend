import 'dart:typed_data';

import '../../../../core/network/api_client.dart';
import '../models/prescription_model.dart';

class PrescriptionApiService {
  const PrescriptionApiService(this._client);

  final ApiClient _client;

  Future<List<PrescriptionModel>> getPrescriptions({
    required String patientId,
  }) async {
    if (patientId.trim().isEmpty) {
      throw ArgumentError.value(patientId, 'patientId');
    }

    final response = await _client.get(
      '/api/prescriptions?patient_id=${Uri.encodeQueryComponent(patientId)}',
    );

    final body = _responseBody(response.data);

    if (body['success'] != true || body['data'] is! List) {
      throw const FormatException('Invalid prescription list response');
    }

    final records = body['data'] as List<dynamic>;

    return records
        .map((record) {
          return PrescriptionModel.fromJson(_record(record));
        })
        .toList(growable: false);
  }

  Future<PrescriptionModel> getPrescription(String prescriptionId) async {
    if (prescriptionId.trim().isEmpty) {
      throw ArgumentError.value(prescriptionId, 'prescriptionId');
    }

    final response = await _client.get(
      '/api/prescriptions/${Uri.encodeComponent(prescriptionId)}',
    );

    final body = _responseBody(response.data);

    if (body['success'] != true) {
      throw const FormatException('Invalid prescription details response');
    }

    return PrescriptionModel.fromJson(_record(body['data']));
  }

  static Map<String, dynamic> _responseBody(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid prescription API response');
    }

    return value;
  }

  static Map<String, dynamic> _record(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid prescription record');
    }

    return value;
  }

  static const int maxDocumentBytes = 10 * 1024 * 1024;

  /// Returns document bytes in memory, never a public URL.
  ///
  /// Dio's authenticated interceptor supplies the Firebase token.
  Future<Uint8List> getPrescriptionFile(PrescriptionModel prescription) async {
    final id = prescription.id.trim();

    if (id.isEmpty) {
      throw ArgumentError.value(
        prescription.id,
        'prescription.id',
        'Prescription ID is required',
      );
    }

    final expectedMime = prescription.mimeType.toLowerCase();

    const acceptedTypes = {'application/pdf', 'image/jpeg', 'image/png'};

    if (!acceptedTypes.contains(expectedMime)) {
      throw const FormatException('Unsupported prescription document type');
    }

    if (prescription.fileSizeBytes <= 0 ||
        prescription.fileSizeBytes > maxDocumentBytes) {
      throw const FormatException('Invalid prescription document size');
    }

    final response = await _client.getBytes(
      '/api/prescriptions/${Uri.encodeComponent(id)}/file',
    );

    final contentType = response.headers
        .value('content-type')
        ?.split(';')
        .first
        .trim()
        .toLowerCase();

    if (contentType != expectedMime) {
      throw const FormatException('Prescription document MIME mismatch');
    }

    final rawBytes = response.data;

    if (rawBytes == null ||
        rawBytes.isEmpty ||
        rawBytes.length > maxDocumentBytes ||
        rawBytes.length != prescription.fileSizeBytes) {
      throw const FormatException('Invalid prescription document length');
    }

    final bytes = Uint8List.fromList(rawBytes);

    bool matchesSignature() {
      if (expectedMime == 'application/pdf') {
        return bytes.length >= 5 &&
            bytes[0] == 0x25 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x44 &&
            bytes[3] == 0x46 &&
            bytes[4] == 0x2D;
      }

      if (expectedMime == 'image/jpeg') {
        return bytes.length >= 3 &&
            bytes[0] == 0xFF &&
            bytes[1] == 0xD8 &&
            bytes[2] == 0xFF;
      }

      const png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

      if (bytes.length < png.length) return false;

      for (var i = 0; i < png.length; i++) {
        if (bytes[i] != png[i]) return false;
      }

      return true;
    }

    if (!matchesSignature()) {
      throw const FormatException('Invalid prescription document signature');
    }

    return bytes;
  }
}
