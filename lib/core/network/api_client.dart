import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../features/auth/data/services/firebase_auth_service.dart';
import 'auth_interceptor.dart';

class ApiClient {
  ApiClient({required FirebaseAuthService authService, Dio? dio})
    : _dio = dio ?? Dio() {
    const configuredBaseUrl = String.fromEnvironment(
      'MEDIMATE_API_BASE_URL',
      defaultValue: '',
    );

    final baseUrl = configuredBaseUrl.isNotEmpty
        ? configuredBaseUrl
        : (kDebugMode ? 'http://127.0.0.1:5000' : '');

    if (baseUrl.isEmpty) {
      throw StateError('MEDIMATE_API_BASE_URL is required outside debug mode');
    }

    final uri = Uri.tryParse(baseUrl);

    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw ArgumentError.value(
        baseUrl,
        'MEDIMATE_API_BASE_URL',
        'Must be an absolute HTTP or HTTPS URL',
      );
    }

    if (!kDebugMode && uri.scheme != 'https') {
      throw StateError('HTTPS is required outside debug mode');
    }

    _dio.options = _dio.options.copyWith(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Accept': 'application/json'},
    );

    _dio.interceptors.insert(0, AuthInterceptor(authService));
  }

  final Dio _dio;

  Future<Response<dynamic>> get(String path) {
    return _dio.get<dynamic>(path);
  }

  Future<Response<dynamic>> post(String path, {Object? data}) {
    return _dio.post<dynamic>(path, data: data);
  }

  Future<Response<dynamic>> patch(String path, {Object? data}) {
    return _dio.patch<dynamic>(path, data: data);
  }
}
