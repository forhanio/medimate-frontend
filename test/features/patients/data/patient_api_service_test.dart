import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/patients/data/models/patient_model.dart';
import 'package:medimate_app/features/patients/data/services/patient_api_service.dart';

class FakePatientAuthService implements FirebaseAuthService {
  @override
  Future<String?> getIdToken() async => 'patient-test-token';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const patientId = '123e4567-e89b-42d3-a456-426614174000';

final patientRecord = <String, dynamic>{
  'id': patientId,
  'user_id': 'database-user-123',
  'display_name': 'Test Patient',
  'relationship': 'OTHER',
  'date_of_birth': null,
  'timezone': 'Asia/Dhaka',
  'allergies': null,
  'medical_conditions': null,
};

PatientApiService makeService({
  required void Function(RequestOptions) inspect,
  required Object? responseData,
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

  return PatientApiService(
    ApiClient(authService: FakePatientAuthService(), dio: dio),
  );
}

void main() {
  group('Patient API Service', () {
    test('GET list sends Firebase authorization', () async {
      String? method;
      String? path;
      String? token;

      final service = makeService(
        inspect: (options) {
          method = options.method;
          path = options.path;
          token = options.headers['Authorization'] as String?;
        },
        responseData: {
          'success': true,
          'data': [patientRecord],
        },
      );

      final patients = await service.getPatients();

      expect(method, 'GET');
      expect(path, '/api/patients');
      expect(token, 'Bearer patient-test-token');
      expect(patients, hasLength(1));
      expect(patients.single.id, patientId);
    });

    test('GET single patient parses its record', () async {
      String? path;

      final service = makeService(
        inspect: (options) => path = options.path,
        responseData: {'success': true, 'data': patientRecord},
      );

      final patient = await service.getPatient(patientId);

      expect(path, '/api/patients/$patientId');
      expect(patient.displayName, 'Test Patient');
    });

    test('POST create sends only allowed patient fields', () async {
      String? method;
      Map<String, dynamic>? sentBody;

      final service = makeService(
        inspect: (options) {
          method = options.method;
          sentBody = Map<String, dynamic>.from(options.data as Map);
        },
        responseData: {'success': true, 'data': patientRecord},
      );

      final patient = await service.createPatient(
        const PatientInput(displayName: 'Test Patient', relationship: 'OTHER'),
      );

      expect(method, 'POST');
      expect(sentBody?['display_name'], 'Test Patient');
      expect(sentBody?['relationship'], 'OTHER');
      expect(sentBody?.containsKey('user_id'), isFalse);
      expect(sentBody?.containsKey('firebase_uid'), isFalse);
      expect(patient.id, patientId);
    });

    test('PATCH update sends correct patient identifier', () async {
      String? method;
      String? path;

      final service = makeService(
        inspect: (options) {
          method = options.method;
          path = options.path;
        },
        responseData: {
          'success': true,
          'data': {...patientRecord, 'display_name': 'Updated Test'},
        },
      );

      final patient = await service.updatePatient(
        patientId,
        const PatientInput(displayName: 'Updated Test', relationship: 'OTHER'),
      );

      expect(method, 'PATCH');
      expect(path, '/api/patients/$patientId');
      expect(patient.displayName, 'Updated Test');
    });

    test('DELETE family member validates the returned record ID', () async {
      String? method;
      String? path;

      final service = makeService(
        inspect: (options) {
          method = options.method;
          path = options.path;
        },
        responseData: {
          'success': true,
          'data': {'id': patientId},
        },
      );

      await service.deleteFamilyMember(patientId);

      expect(method, 'DELETE');
      expect(path, '/api/patients/$patientId');
    });

    test('rejects malformed patient list response', () async {
      final service = makeService(
        inspect: (_) {},
        responseData: {
          'success': true,
          'data': {'invalid': true},
        },
      );

      await expectLater(service.getPatients(), throwsA(isA<FormatException>()));
    });

    test('rejects malformed patient details response', () async {
      final service = makeService(
        inspect: (_) {},
        responseData: {
          'success': true,
          'data': {'id': patientId},
        },
      );

      await expectLater(
        service.getPatient(patientId),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
