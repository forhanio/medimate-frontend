import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/patients/data/models/patient_model.dart';

void main() {
  final sampleJson = <String, dynamic>{
    'id': 'patient-123',
    'user_id': 'postgres-user-456',
    'display_name': 'Test Patient',
    'relationship': 'SELF',
    'timezone': 'Asia/Dhaka',
    'date_of_birth': '2000-02-29',
    'allergies': null,
    'medical_conditions': null,
  };

  test('parses a valid PostgreSQL patient record', () {
    final patient = PatientModel.fromJson(sampleJson);

    expect(patient.id, 'patient-123');
    expect(patient.userId, 'postgres-user-456');
    expect(patient.displayName, 'Test Patient');
    expect(patient.relationship, 'SELF');
    expect(patient.dateOfBirth, '2000-02-29');
  });

  test('accepts optional null medical fields', () {
    final patient = PatientModel.fromJson(sampleJson);

    expect(patient.allergies, isNull);
    expect(patient.medicalConditions, isNull);
  });

  test('rejects missing required patient identifier', () {
    final invalidJson = Map<String, dynamic>.from(sampleJson)..remove('id');

    expect(
      () => PatientModel.fromJson(invalidJson),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects an invalid optional field type', () {
    final invalidJson = Map<String, dynamic>.from(sampleJson)
      ..['allergies'] = 123;

    expect(
      () => PatientModel.fromJson(invalidJson),
      throwsA(isA<FormatException>()),
    );
  });

  test('serializes allowed patient input fields only', () {
    const input = PatientInput(
      displayName: '  Test Patient  ',
      relationship: 'OTHER',
      timezone: 'Asia/Dhaka',
    );

    final json = input.toJson();

    expect(json['display_name'], 'Test Patient');
    expect(json['relationship'], 'OTHER');
    expect(json['timezone'], 'Asia/Dhaka');
    expect(json.containsKey('user_id'), isFalse);
    expect(json.containsKey('firebase_uid'), isFalse);
    expect(json.containsKey('id'), isFalse);
  });

  test('creates editable input from existing patient', () {
    final patient = PatientModel.fromJson(sampleJson);
    final input = PatientInput.fromPatient(patient);

    expect(input.displayName, patient.displayName);
    expect(input.relationship, patient.relationship);
    expect(input.dateOfBirth, patient.dateOfBirth);
  });
}
