import 'package:dio/dio.dart';

import '../../features/auth/data/services/firebase_auth_service.dart';

class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._authService);

  final FirebaseAuthService _authService;

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      // Public username availability must work before sign-in.
      // All other requests still require a Firebase ID token.
      if (options.method.toUpperCase() == 'GET' &&
          options.uri.path == '/api/auth/username-availability') {
        return handler.next(options);
      }

      final token = await _authService.getIdToken();

      if (token == null || token.isEmpty) {
        return handler.reject(
          DioException(
            requestOptions: options,
            type: DioExceptionType.unknown,
            error: StateError('User is not authenticated'),
          ),
        );
      }

      options.headers['Authorization'] = 'Bearer $token';

      return handler.next(options);
    } catch (error) {
      return handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.unknown,
          error: error,
        ),
      );
    }
  }
}
