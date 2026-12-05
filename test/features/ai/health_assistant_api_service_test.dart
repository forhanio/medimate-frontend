import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/ai/data/services/health_assistant_api_service.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';

class FakeAuthService implements FirebaseAuthService {
  @override
  Future<String?> getIdToken() async => 'test-id-token';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('posts authenticated question and parses provider answer', () async {
    final dio = Dio();
    String? method;
    String? path;
    String? authorization;
    Object? requestBody;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          method = options.method;
          path = options.path;
          authorization = options.headers['Authorization'] as String?;
          requestBody = options.data;
          handler.resolve(
            Response<dynamic>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'success': true,
                'data': {
                  'answer': 'Consult a clinician for personal advice.',
                  'disclaimer': 'General information only.',
                  'model': 'configured-model',
                },
              },
            ),
          );
        },
      ),
    );
    final service = HealthAssistantApiService(
      ApiClient(authService: FakeAuthService(), dio: dio),
    );

    final reply = await service.ask('  General question  ');

    expect(method, 'POST');
    expect(path, '/api/ai/health-assistant');
    expect(authorization, 'Bearer test-id-token');
    expect(requestBody, {'message': 'General question'});
    expect(reply.model, 'configured-model');
    expect(reply.answer, 'Consult a clinician for personal advice.');
  });

  test('rejects empty and oversized questions before network request', () async {
    final dio = Dio();
    var contacted = false;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          contacted = true;
          handler.next(options);
        },
      ),
    );
    final service = HealthAssistantApiService(
      ApiClient(authService: FakeAuthService(), dio: dio),
    );

    await expectLater(service.ask('   '), throwsArgumentError);
    await expectLater(service.ask('x' * 4001), throwsArgumentError);
    expect(contacted, isFalse);
  });

  test('rejects malformed provider response', () async {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) => handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: {'success': true, 'data': {'answer': ''}},
          ),
        ),
      ),
    );
    final service = HealthAssistantApiService(
      ApiClient(authService: FakeAuthService(), dio: dio),
    );

    await expectLater(service.ask('Question'), throwsFormatException);
  });
}
