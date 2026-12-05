import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/patients/data/models/patient_model.dart';

void main() {
  test('family filters SELF and retains other patient relationships', () {
    PatientModel patient(String id, String relationship) => PatientModel(
      id: id,
      userId: 'owner',
      displayName: id,
      relationship: relationship,
      timezone: 'Asia/Dhaka',
    );
    final patients = [
      patient('self', 'SELF'),
      patient('mother', 'MOTHER'),
      patient('child', 'CHILD'),
    ];
    final family = patients.where((p) => p.relationship != 'SELF').toList();
    expect(family.map((p) => p.id).toList(), ['mother', 'child']);
  });
}
