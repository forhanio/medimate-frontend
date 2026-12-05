import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/prescription/data/services/prescription_api_service.dart';

class MockApiClient extends Mock implements ApiClient {}

void main() {
  late MockApiClient client;
  late PrescriptionApiService service;

  Map<String, dynamic> record({
    String id = 'prescription-1',
    int fileSize = 614,
  }) => {
    'id': id,
    'patient_profile_id': 'patient-1',
    'original_filename': 'synthetic.pdf',
    'mime_type': 'application/pdf',
    'file_size_bytes': fileSize,
    'prescription_date': null,
    'created_at': '2026-11-19T10:30:00.000Z',
  };

  Response<dynamic> response(Object? body) => Response<dynamic>(
    data: body,
    statusCode: 200,
    requestOptions: RequestOptions(path: '/api/prescriptions'),
  );

  setUp(() {
    client = MockApiClient();
    service = PrescriptionApiService(client);
  });

  test('loads the authenticated patient prescription list', () async {
    when(() => client.get('/api/prescriptions?patient_id=patient-1'))
        .thenAnswer(
          (_) async => response({
            'success': true,
            'data': [record(), record(id: 'prescription-2')],
          }),
        );

    final prescriptions = await service.getPrescriptions(
      patientId: 'patient-1',
    );

    expect(prescriptions, hasLength(2));
    expect(prescriptions.first.id, 'prescription-1');
    expect(prescriptions.last.id, 'prescription-2');

    verify(() => client.get('/api/prescriptions?patient_id=patient-1'))
        .called(1);
  });

  test('supports empty prescription lists', () async {
    when(() => client.get(any()))
        .thenAnswer((_) async => response({'success': true, 'data': []}));

    final prescriptions = await service.getPrescriptions(
      patientId: 'patient-1',
    );

    expect(prescriptions, isEmpty);
  });

  test('loads a single prescription', () async {
    when(() => client.get('/api/prescriptions/prescription-1'))
        .thenAnswer((_) async => response({'success': true, 'data': record()}));

    final prescription = await service.getPrescription('prescription-1');

    expect(prescription.id, 'prescription-1');
    expect(prescription.originalFilename, 'synthetic.pdf');
  });

  test('rejects empty patient ID without an HTTP call', () async {
    await expectLater(
      service.getPrescriptions(patientId: '  '),
      throwsA(isA<ArgumentError>()),
    );

    verifyNever(() => client.get(any()));
  });

  test('rejects empty prescription ID without an HTTP call', () async {
    await expectLater(
      service.getPrescription(''),
      throwsA(isA<ArgumentError>()),
    );

    verifyNever(() => client.get(any()));
  });

  test('rejects an invalid list response', () async {
    when(() => client.get(any())).thenAnswer(
      (_) async => response({'success': true, 'data': 'not-a-list'}),
    );

    await expectLater(
      service.getPrescriptions(patientId: 'patient-1'),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects an invalid details response', () async {
    when(() => client.get(any()))
        .thenAnswer((_) async => response({'success': false, 'data': null}));

    await expectLater(
      service.getPrescription('prescription-1'),
      throwsA(isA<FormatException>()),
    );
  });

  test('uploads a validated PDF as authenticated multipart data', () async {
    when(() => client.post('/api/prescriptions', data: any(named: 'data')))
        .thenAnswer(
          (_) async => response({'success': true, 'data': record(fileSize: 5)}),
        );

    final uploaded = await service.uploadPrescription(
      patientId: 'patient-1',
      fileName: 'synthetic.pdf',
      bytes: Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D]),
    );

    expect(uploaded.patientProfileId, 'patient-1');
    expect(uploaded.fileSizeBytes, 5);
    final form =
        verify(
              () => client.post(
                '/api/prescriptions',
                data: captureAny(named: 'data'),
              ),
            ).captured.single
            as FormData;
    expect(
      form.fields.any(
        (field) => field.key == 'patient_id' && field.value == 'patient-1',
      ),
      isTrue,
    );
    expect(form.files.single.key, 'file');
    expect(form.files.single.value.contentType.toString(), 'application/pdf');
  });

  test('rejects unsupported or invalid files before upload', () async {
    await expectLater(
      service.uploadPrescription(
        patientId: 'patient-1',
        fileName: 'notes.txt',
        bytes: Uint8List.fromList([1, 2, 3]),
      ),
      throwsA(isA<FormatException>()),
    );
    await expectLater(
      service.uploadPrescription(
        patientId: 'patient-1',
        fileName: 'fake.pdf',
        bytes: Uint8List.fromList([1, 2, 3]),
      ),
      throwsA(isA<FormatException>()),
    );
    verifyNever(() => client.post(any(), data: any(named: 'data')));
  });

  test('propagates network errors', () async {
    when(() => client.get(any())).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/api/prescriptions'),
        type: DioExceptionType.connectionError,
      ),
    );

    await expectLater(
      service.getPrescriptions(patientId: 'patient-1'),
      throwsA(isA<DioException>()),
    );
  });
}
