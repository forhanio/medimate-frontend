import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/prescription/data/models/prescription_model.dart';

void main() {
  Map<String, dynamic> validJson() => {
    'id': 'prescription-1',
    'patient_profile_id': 'patient-1',
    'original_filename': 'synthetic.pdf',
    'mime_type': 'application/pdf',
    'file_size_bytes': 614,
    'prescription_date': '2026-11-19',
    'created_at': '2026-11-19T10:30:00.000Z',
  };

  group('PrescriptionModel', () {
    test('parses a valid prescription', () {
      final model = PrescriptionModel.fromJson(validJson());

      expect(model.id, 'prescription-1');
      expect(model.patientProfileId, 'patient-1');
      expect(model.originalFilename, 'synthetic.pdf');
      expect(model.mimeType, 'application/pdf');
      expect(model.fileSizeBytes, 614);
      expect(model.prescriptionDate, DateTime(2026, 11, 19));
      expect(model.createdAt.isUtc, isTrue);
    });

    test('accepts file size as numeric string', () {
      final json = validJson();
      json['file_size_bytes'] = '614';

      expect(PrescriptionModel.fromJson(json).fileSizeBytes, 614);
    });

    test('accepts null prescription date', () {
      final json = validJson();
      json['prescription_date'] = null;

      expect(PrescriptionModel.fromJson(json).prescriptionDate, isNull);
    });

    test('rejects a missing required field', () {
      final json = validJson()..remove('id');

      expect(
        () => PrescriptionModel.fromJson(json),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects a negative file size', () {
      final json = validJson();
      json['file_size_bytes'] = -1;

      expect(
        () => PrescriptionModel.fromJson(json),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects an invalid date', () {
      final json = validJson();
      json['created_at'] = 'invalid-date';

      expect(
        () => PrescriptionModel.fromJson(json),
        throwsA(isA<FormatException>()),
      );
    });

    test('does not expose private file_key', () {
      final json = validJson();
      json['file_key'] = 'private-storage-key';

      final model = PrescriptionModel.fromJson(json);

      expect(model.id, 'prescription-1');
      expect(
        PrescriptionModel.fromJson(json).toString(),
        isNot(contains('private-storage-key')),
      );
    });
  });
}
