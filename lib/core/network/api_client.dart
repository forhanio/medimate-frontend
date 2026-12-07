import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../features/auth/data/services/firebase_auth_service.dart';
import 'auth_interceptor.dart';

String resolveApiBaseUrl({required String configured, required bool isDebug}) {
  final baseUrl = configured.trim().isNotEmpty
      ? configured.trim()
      : (isDebug ? 'http://127.0.0.1:5000' : '');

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
  if (!isDebug && uri.scheme != 'https') {
    throw StateError('HTTPS is required outside debug mode');
  }
  return baseUrl.replaceFirst(RegExp(r'/$'), '');
}

class ApiClient {
  ApiClient({required FirebaseAuthService authService, Dio? dio})
    : _dio = dio ?? Dio() {
    const configuredBaseUrl = String.fromEnvironment(
      'MEDIMATE_API_BASE_URL',
      defaultValue: '',
    );
    final baseUrl = resolveApiBaseUrl(
      configured: configuredBaseUrl,
      isDebug: kDebugMode,
    );

    _dio.options = _dio.options.copyWith(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Accept': 'application/json'},
    );

    _dio.interceptors.insert(0, AuthInterceptor(authService));
  }

  final Dio _dio;

  /// Uses the existing Firebase authentication interceptor.

  static const int maxBinaryResponseBytes = 10 * 1024 * 1024;

  /// Authenticated binary download with a strict memory limit.
  Future<Response<List<int>>> getBytes(
    String path, {
    int maxBytes = maxBinaryResponseBytes,
  }) async {
    if (maxBytes <= 0 || maxBytes > maxBinaryResponseBytes) {
      throw ArgumentError.value(
        maxBytes,
        'maxBytes',
        'Invalid binary response limit',
      );
    }

    final response = await _dio.get<ResponseBody>(
      path,
      options: Options(
        responseType: ResponseType.stream,
        headers: {
          'Accept': 'application/pdf, image/jpeg, image/png',
          'Cache-Control': 'no-store',
        },
      ),
    );

    final declaredLength = response.headers.value('content-length');

    if (declaredLength != null) {
      final length = int.tryParse(declaredLength.trim());

      if (length == null || length < 0 || length > maxBytes) {
        throw const FormatException('Invalid binary response content length');
      }
    }

    final body = response.data;

    if (body == null) {
      throw const FormatException('Missing binary response body');
    }

    final buffer = BytesBuilder(copy: false);
    var totalBytes = 0;

    // Throwing inside await-for cancels stream subscription.
    await for (final chunk in body.stream) {
      if (chunk.length > maxBytes - totalBytes) {
        throw const FormatException('Binary response exceeds maximum size');
      }

      buffer.add(chunk);
      totalBytes += chunk.length;
    }

    if (declaredLength != null &&
        totalBytes != int.parse(declaredLength.trim())) {
      throw const FormatException('Binary response content length mismatch');
    }

    return Response<List<int>>(
      data: buffer.takeBytes(),
      headers: response.headers,
      requestOptions: response.requestOptions,
      statusCode: response.statusCode,
      statusMessage: response.statusMessage,
    );
  }

  /// Opens an authenticated SSE stream without Dio's ordinary receive timeout.
  /// Caller MUST cancel the supplied token on screen disposal.
  Future<Response<ResponseBody>> getEventStream(
    String path, {
    required CancelToken cancelToken,
  }) {
    return _dio.get<ResponseBody>(
      path,
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.stream,
        receiveTimeout: Duration.zero,
        headers: {'Accept': 'text/event-stream', 'Cache-Control': 'no-cache'},
      ),
    );
  }

  Future<Response<dynamic>> get(String path) {
    return _dio.get<dynamic>(path);
  }

  Future<Response<dynamic>> post(
    String path, {
    Object? data,
    Map<String, Object>? headers,
  }) {
    return _dio.post<dynamic>(
      path,
      data: data,
      options: Options(headers: headers),
    );
  }

  Future<Response<dynamic>> patch(String path, {Object? data}) {
    return _dio.patch<dynamic>(path, data: data);
  }

  Future<Response<dynamic>> put(String path, {Object? data}) {
    return _dio.put<dynamic>(path, data: data);
  }

  Future<Response<dynamic>> delete(String path) {
    return _dio.delete<dynamic>(path);
  }
}
