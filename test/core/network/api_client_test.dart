import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/auth/data/services/auth_api_service.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';

class FakeAuthService implements FirebaseAuthService {
  FakeAuthService(this.token);

  final String? token;

  @override
  Future<String?> getIdToken() async => token;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Dio createMockDio({
  required void Function(RequestOptions options) onRequest,
  Object? responseData,
}) {
  final dio = Dio();

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        onRequest(options);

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

  return dio;
}

void main() {
  group('API base URL configuration', () {
    test('uses loopback only for debug when no value is configured', () {
      expect(
        resolveApiBaseUrl(configured: '', isDebug: true),
        'http://127.0.0.1:5000',
      );
    });

    test('requires HTTPS outside debug mode', () {
      expect(
        () => resolveApiBaseUrl(
          configured: 'http://example.test:5000',
          isDebug: false,
        ),
        throwsA(isA<StateError>()),
      );
      expect(
        resolveApiBaseUrl(
          configured: ' https://api.example.test/base/ ',
          isDebug: false,
        ),
        'https://api.example.test/base',
      );
    });

    test('rejects missing production value and malformed URLs', () {
      expect(
        () => resolveApiBaseUrl(configured: '', isDebug: false),
        throwsA(isA<StateError>()),
      );
      expect(
        () => resolveApiBaseUrl(configured: 'api.example.test', isDebug: false),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('Authenticated API client', () {
    test('attaches Firebase Bearer token', () async {
      String? authorization;

      final dio = createMockDio(
        onRequest: (options) {
          authorization = options.headers['Authorization'] as String?;
        },
        responseData: {'success': true},
      );

      final client = ApiClient(
        authService: FakeAuthService('test-id-token'),
        dio: dio,
      );

      await client.get('/api/auth/me');

      expect(authorization, 'Bearer test-id-token');
    });

    test('rejects request when Firebase token is missing', () async {
      var requestReachedTransport = false;

      final dio = createMockDio(
        onRequest: (_) {
          requestReachedTransport = true;
        },
      );

      final client = ApiClient(authService: FakeAuthService(null), dio: dio);

      await expectLater(
        client.get('/api/auth/me'),
        throwsA(isA<DioException>()),
      );

      expect(requestReachedTransport, isFalse);
    });

    test('parses authenticated user response', () async {
      final dio = createMockDio(
        onRequest: (_) {},
        responseData: {
          'success': true,
          'data': {
            'uid': 'firebase-user-123',
            'email': 'verified@example.com',
            'emailVerified': true,
          },
        },
      );

      final client = ApiClient(
        authService: FakeAuthService('test-token'),
        dio: dio,
      );

      final service = AuthApiService(client);
      final user = await service.getMe();

      expect(user.uid, 'firebase-user-123');
      expect(user.email, 'verified@example.com');
      expect(user.emailVerified, isTrue);
    });

    test('rejects malformed authenticated user data', () async {
      final dio = createMockDio(
        onRequest: (_) {},
        responseData: {
          'success': true,
          'data': {'emailVerified': true},
        },
      );

      final service = AuthApiService(
        ApiClient(authService: FakeAuthService('test-token'), dio: dio),
      );

      await expectLater(service.getMe(), throwsA(isA<FormatException>()));
    });

    test('sends authenticated profile sync request', () async {
      String? authorization;
      String? method;
      String? path;

      final dio = createMockDio(
        onRequest: (options) {
          authorization = options.headers['Authorization'] as String?;
          method = options.method;
          path = options.path;
        },
        responseData: {
          'success': true,
          'data': {'id': 'postgres-user-123'},
        },
      );

      final service = AuthApiService(
        ApiClient(
          authService: FakeAuthService('firebase-test-token'),
          dio: dio,
        ),
      );

      final id = await service.syncMe();

      expect(method, 'POST');
      expect(path, '/api/auth/sync');
      expect(authorization, 'Bearer firebase-test-token');
      expect(id, 'postgres-user-123');
    });

    test('rejects sync response without database user ID', () async {
      final dio = createMockDio(
        onRequest: (_) {},
        responseData: {'success': true, 'data': <String, dynamic>{}},
      );

      final service = AuthApiService(
        ApiClient(
          authService: FakeAuthService('firebase-test-token'),
          dio: dio,
        ),
      );

      await expectLater(service.syncMe(), throwsA(isA<FormatException>()));
    });
  });

  group('bounded binary streaming', () {
    Dio binaryDio({
      required ResponseBody body,
      void Function(RequestOptions)? onRequest,
      Map<String, List<String>> headers = const {},
    }) {
      final dio = Dio();

      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            onRequest?.call(options);

            handler.resolve(
              Response<ResponseBody>(
                requestOptions: options,
                statusCode: 200,
                data: body,
                headers: Headers.fromMap(headers),
              ),
            );
          },
        ),
      );

      return dio;
    }

    test('attaches token and streams binary bytes', () async {
      String? authorization;
      ResponseType? responseType;

      final bytes = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D]);

      final dio = binaryDio(
        body: ResponseBody.fromBytes(bytes, 200),
        headers: {
          'content-type': ['application/pdf'],
          'content-length': ['5'],
        },
        onRequest: (options) {
          authorization = options.headers['Authorization'] as String?;
          responseType = options.responseType;
        },
      );

      final client = ApiClient(
        authService: FakeAuthService('binary-test-token'),
        dio: dio,
      );

      final result = await client.getBytes('/api/prescriptions/rx-1/file');

      expect(authorization, 'Bearer binary-test-token');
      expect(responseType, ResponseType.stream);
      expect(result.data, orderedEquals(bytes));
    });

    test('missing token blocks binary request', () async {
      var reachedTransport = false;

      final dio = binaryDio(
        body: ResponseBody.fromBytes([1, 2, 3], 200),
        onRequest: (_) {
          reachedTransport = true;
        },
      );

      final client = ApiClient(authService: FakeAuthService(null), dio: dio);

      await expectLater(
        client.getBytes('/api/prescriptions/rx-1/file'),
        throwsA(isA<DioException>()),
      );

      expect(reachedTransport, isFalse);
    });

    test('rejects oversized content-length', () async {
      final dio = binaryDio(
        body: ResponseBody.fromBytes([1], 200),
        headers: {
          'content-length': ['6'],
        },
      );

      final client = ApiClient(
        authService: FakeAuthService('test-token'),
        dio: dio,
      );

      await expectLater(
        client.getBytes('/api/prescriptions/rx-1/file', maxBytes: 5),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects oversized chunked response', () async {
      final stream = Stream<Uint8List>.fromIterable([
        Uint8List.fromList([1, 2, 3]),
        Uint8List.fromList([4, 5, 6]),
      ]);

      final dio = binaryDio(body: ResponseBody(stream, 200));

      final client = ApiClient(
        authService: FakeAuthService('test-token'),
        dio: dio,
      );

      await expectLater(
        client.getBytes('/api/prescriptions/rx-1/file', maxBytes: 5),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
