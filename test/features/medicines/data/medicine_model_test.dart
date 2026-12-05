import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/medicines/data/models/medicine_model.dart';

void main() {
  final sample = <String, dynamic>{
    'id': 'medicine-test-id',
    'patient_profile_id': 'patient-test-id',
    'name': 'Synthetic Test Medicine',
    'strength': '100 mg',
    'dosage_form': 'Tablet',
    'stock_quantity': '3.125',
    'refill_threshold': '5.000',
    'refill_needed': true,
    'stock_unit': 'tablets',
    'instructions': null,
    'is_active': true,
  };

  test('parses a valid medicine record', () {
    final medicine = MedicineModel.fromJson(sample);

    expect(medicine.name, 'Synthetic Test Medicine');
    expect(medicine.stockQuantity, '3.125');
    expect(medicine.isActive, isTrue);
    expect(medicine.refillThreshold, '5.000');
    expect(medicine.refillNeeded, isTrue);
  });

  test('rejects missing required fields', () {
    final invalid = Map<String, dynamic>.from(sample)
      ..remove('patient_profile_id');

    expect(
      () => MedicineModel.fromJson(invalid),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects invalid active status', () {
    final invalid = Map<String, dynamic>.from(sample)..['is_active'] = 'true';

    expect(
      () => MedicineModel.fromJson(invalid),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects invalid refill alert state', () {
    final invalid = Map<String, dynamic>.from(sample)
      ..['refill_needed'] = 'true';

    expect(
      () => MedicineModel.fromJson(invalid),
      throwsA(isA<FormatException>()),
    );
  });

  test('create payload includes the patient identifier', () {
    const input = MedicineInput(
      patientProfileId: 'patient-test-id',
      name: 'Test Medicine',
      stockUnit: 'tablets',
      stockQuantity: 2,
      refillThreshold: 5,
    );

    expect(input.toCreateJson()['patient_profile_id'], 'patient-test-id');
    expect(input.toCreateJson().containsKey('user_id'), isFalse);
    expect(input.toCreateJson()['refill_threshold'], 5);
  });

  test('update payload cannot change ownership', () {
    const input = MedicineInput(
      patientProfileId: 'patient-test-id',
      name: 'Updated Medicine',
      stockUnit: 'tablets',
      stockQuantity: 3.125,
      refillThreshold: 2,
    );

    final body = input.toUpdateJson();

    expect(body['name'], 'Updated Medicine');
    expect(body['stock_quantity'], 3.125);
    expect(body['refill_threshold'], 2);
    expect(body.containsKey('patient_profile_id'), isFalse);
    expect(body.containsKey('user_id'), isFalse);
  });
}
