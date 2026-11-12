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
}
