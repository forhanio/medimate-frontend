import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';
import '../models/health_assistant_reply.dart';

class HealthAssistantApiService {
  const HealthAssistantApiService(this._client);
  final ApiClient _client;

  Future<HealthAssistantReply> ask(String message) async {
    final question = message.trim();
    if (question.isEmpty || question.length > 4000) {
      throw ArgumentError.value(message, 'message');
    }

    final response = await _client.post(
      '/api/ai/health-assistant',
      data: {'message': question},
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['success'] != true ||
        body['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid health assistant response');
    }
    return HealthAssistantReply.fromJson(
      body['data'] as Map<String, dynamic>,
    );
  }

  static String errorMessage(Object error) {
    if (error is DioException) {
      return switch (error.response?.statusCode) {
        401 => 'Session expired. Sign in again.',
        403 => 'Verify your email to use the AI assistant.',
        422 => 'Enter a health question of 1-4000 characters.',
        429 => 'AI assistant request limit reached. Try again shortly.',
        502 => 'The configured AI provider is unavailable.',
        503 => 'AI assistant is not configured on the backend.',
        _ => 'Unable to contact the AI assistant. Please retry.',
      };
    }
    if (error is FormatException) return 'AI provider returned an invalid answer.';
    return 'Unable to contact the AI assistant. Please retry.';
  }
}
