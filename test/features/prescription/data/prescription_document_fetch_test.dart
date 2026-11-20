import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/prescription/data/models/prescription_model.dart';
import 'package:medimate_app/features/prescription/data/services/prescription_api_service.dart';

class MockApiClient extends Mock implements ApiClient {}

void main() {
  late MockApiClient client;
  late PrescriptionApiService service;

  final pdf = '%PDF-1.4\n%%EOF\n'.codeUnits;
  final jpeg = <int>[0xFF, 0xD8, 0xFF, 0xD9];
  final png = <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

  PrescriptionModel record(String mime, int size, {String id = 'rx-1'}) =>
      PrescriptionModel(
        id: id,
        patientProfileId: 'patient-1',
        originalFilename: 'synthetic-file',
        mimeType: mime,
        fileSizeBytes: size,
        createdAt: DateTime.utc(2026, 11, 20),
      );

  Response<List<int>> binary(List<int> bytes, String mime) =>
      Response<List<int>>(
        data: bytes,
        statusCode: 200,
        headers: Headers.fromMap({
          'content-type': [mime],
          'cache-control': ['no-store'],
        }),
        requestOptions: RequestOptions(path: '/api/prescriptions/rx-1/file'),
      );

  setUp(() {
    client = MockApiClient();
    service = PrescriptionApiService(client);
  });

  test('fetches valid PDF bytes', () async {
    when(() => client.getBytes(any()))
        .thenAnswer((_) async => binary(pdf, 'application/pdf'));

    final result = await service.getPrescriptionFile(
      record('application/pdf', pdf.length),
    );

    expect(result, orderedEquals(pdf));

    verify(() => client.getBytes('/api/prescriptions/rx-1/file')).called(1);
  });

  test('fetches valid JPEG bytes', () async {
    when(() => client.getBytes(any()))
        .thenAnswer((_) async => binary(jpeg, 'image/jpeg'));

    final result = await service.getPrescriptionFile(
      record('image/jpeg', jpeg.length),
    );

    expect(result, orderedEquals(jpeg));
  });

  test('fetches valid PNG bytes', () async {
    when(() => client.getBytes(any()))
        .thenAnswer((_) async => binary(png, 'image/png'));

    final result = await service.getPrescriptionFile(
      record('image/png', png.length),
    );

    expect(result, orderedEquals(png));
  });

  test('rejects mismatched HTTP MIME type', () async {
    when(() => client.getBytes(any()))
        .thenAnswer((_) async => binary(pdf, 'image/png'));

    await expectLater(
      service.getPrescriptionFile(record('application/pdf', pdf.length)),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects wrong document signature', () async {
    final wrong = List<int>.filled(pdf.length, 0x41);

    when(() => client.getBytes(any()))
        .thenAnswer((_) async => binary(wrong, 'application/pdf'));

    await expectLater(
      service.getPrescriptionFile(record('application/pdf', wrong.length)),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects mismatched file length', () async {
    when(() => client.getBytes(any()))
        .thenAnswer((_) async => binary(pdf, 'application/pdf'));

    await expectLater(
      service.getPrescriptionFile(record('application/pdf', pdf.length + 1)),
      throwsA(isA<FormatException>()),
    );
  });

  test('rejects oversized metadata before network call', () async {
    await expectLater(
      service.getPrescriptionFile(
        record('application/pdf', PrescriptionApiService.maxDocumentBytes + 1),
      ),
      throwsA(isA<FormatException>()),
    );

    verifyNever(() => client.getBytes(any()));
  });

  test('rejects empty prescription ID', () async {
    await expectLater(
      service.getPrescriptionFile(
        record('application/pdf', pdf.length, id: ' '),
      ),
      throwsA(isA<ArgumentError>()),
    );

    verifyNever(() => client.getBytes(any()));
  });

  test('propagates authentication and network errors', () async {
    when(() => client.getBytes(any())).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: '/api/prescriptions/rx-1/file'),
        response: Response(
          statusCode: 401,
          requestOptions: RequestOptions(path: '/'),
        ),
        type: DioExceptionType.badResponse,
      ),
    );

    await expectLater(
      service.getPrescriptionFile(record('application/pdf', pdf.length)),
      throwsA(isA<DioException>()),
    );
  });
}
