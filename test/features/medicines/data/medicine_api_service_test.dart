import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/medicines/data/models/medicine_model.dart';
import 'package:medimate_app/features/medicines/data/services/medicine_api_service.dart';

class FakeMedicineAuth implements FirebaseAuthService {
  @override
  Future<String?> getIdToken() async => 'medicine-test-token';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const patientId = '123e4567-e89b-42d3-a456-426614174000';
const medicineId = '123e4567-e89b-42d3-a456-426614174001';

Map<String, dynamic> medicineRecord({
  String name = 'Synthetic Medicine',
  bool active = true,
}) => {
  'id': medicineId,
  'patient_profile_id': patientId,
  'name': name,
  'strength': '100 mg',
  'dosage_form': 'Tablet',
  'stock_quantity': '20.000',
  'refill_threshold': null,
  'refill_needed': false,
  'stock_unit': 'tablets',
  'instructions': null,
  'is_active': active,
};

MedicineApiService makeService({
  required void Function(RequestOptions) inspect,
  required Object responseData,
}) {
  final dio = Dio();

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        inspect(options);
        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: responseData,
          ),
        );
      },
    ),
  );

  return MedicineApiService(
    ApiClient(authService: FakeMedicineAuth(), dio: dio),
  );
}

void main() {
  test('GET medicines sends authenticated patient query', () async {
    String? method;
    String? path;
    String? authorization;

    final service = makeService(
      inspect: (options) {
        method = options.method;
        path = options.path;
        authorization = options.headers['Authorization'] as String?;
      },
      responseData: {
        'success': true,
        'data': [medicineRecord()],
      },
    );

    final medicines = await service.getMedicines(patientId);

    expect(method, 'GET');
    expect(path, '/api/medicines?patient_id=$patientId');
    expect(authorization, 'Bearer medicine-test-token');
    expect(medicines, hasLength(1));
    expect(medicines.single.id, medicineId);
  });

  test('GET single medicine parses record', () async {
    String? path;

    final service = makeService(
      inspect: (options) => path = options.path,
      responseData: {'success': true, 'data': medicineRecord()},
    );

    final medicine = await service.getMedicine(medicineId);

    expect(path, '/api/medicines/$medicineId');
    expect(medicine.name, 'Synthetic Medicine');
    expect(medicine.stockQuantity, '20.000');
  });

  test('POST creates medicine without user identifiers', () async {
    String? method;
    Map<String, dynamic>? body;

    final service = makeService(
      inspect: (options) {
        method = options.method;
        body = Map<String, dynamic>.from(options.data as Map);
      },
      responseData: {'success': true, 'data': medicineRecord()},
    );

    await service.createMedicine(
      const MedicineInput(
        patientProfileId: patientId,
        name: 'Synthetic Medicine',
        stockUnit: 'tablets',
        stockQuantity: 20,
      ),
    );

    expect(method, 'POST');
    expect(body?['patient_profile_id'], patientId);
    expect(body?['stock_quantity'], 20);
    expect(body?.containsKey('user_id'), isFalse);
    expect(body?.containsKey('firebase_uid'), isFalse);
  });

  test('PATCH update does not change patient ownership', () async {
    String? path;
    Map<String, dynamic>? body;

    final service = makeService(
      inspect: (options) {
        path = options.path;
        body = Map<String, dynamic>.from(options.data as Map);
      },
      responseData: {
        'success': true,
        'data': medicineRecord(name: 'Updated Medicine'),
      },
    );

    final updated = await service.updateMedicine(
      medicineId,
      const MedicineInput(
        patientProfileId: patientId,
        name: 'Updated Medicine',
        stockUnit: 'tablets',
        stockQuantity: 3.125,
      ),
    );

    expect(path, '/api/medicines/$medicineId');
    expect(body?['stock_quantity'], 3.125);
    expect(body?.containsKey('patient_profile_id'), isFalse);
    expect(updated.name, 'Updated Medicine');
  });

  test('PATCH deactivate marks medicine inactive', () async {
    String? method;
    String? path;

    final service = makeService(
      inspect: (options) {
        method = options.method;
        path = options.path;
      },
      responseData: {'success': true, 'data': medicineRecord(active: false)},
    );

    final result = await service.deactivateMedicine(medicineId);

    expect(method, 'PATCH');
    expect(path, '/api/medicines/$medicineId/deactivate');
    expect(result.isActive, isFalse);
  });

  test('rejects malformed medicine list response', () async {
    final service = makeService(
      inspect: (_) {},
      responseData: {
        'success': true,
        'data': {'unexpected': true},
      },
    );

    await expectLater(
      service.getMedicines(patientId),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects malformed medicine details response', () async {
    final service = makeService(
      inspect: (_) {},
      responseData: {
        'success': true,
        'data': {'id': medicineId},
      },
    );

    await expectLater(
      service.getMedicine(medicineId),
      throwsA(isA<FormatException>()),
    );
  });
}
