import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';
import '../models/admin_overview.dart';
import '../models/admin_moderation.dart';

class AdminApiService {
  const AdminApiService(this._client);
  final ApiClient _client;

  Future<AdminOverview> getOverview() async {
    final response = await _client.get('/api/admin/overview');
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['success'] != true ||
        body['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid admin overview response');
    }
    return AdminOverview.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<List<AdminModerationReport>> getOpenReports() async {
    final response = await _client.get('/api/admin/reports?limit=20&offset=0');
    return _list(
      response.data,
      AdminModerationReport.fromJson,
      'Invalid admin reports response',
    );
  }

  Future<List<AdminAuditEntry>> getAuditLog() async {
    final response = await _client.get('/api/admin/audit?limit=20&offset=0');
    return _list(
      response.data,
      AdminAuditEntry.fromJson,
      'Invalid admin audit response',
    );
  }

  Future<List<AdminAccount>> searchAccounts(String query) async {
    final normalized = query.trim();
    if (!RegExp(r'^[a-zA-Z0-9_]{2,50}$').hasMatch(normalized)) {
      throw ArgumentError.value(query, 'query');
    }
    final response = await _client.get(
      '/api/admin/users?query=${Uri.encodeQueryComponent(normalized)}',
    );
    return _list(
      response.data,
      AdminAccount.fromJson,
      'Invalid admin accounts response',
    );
  }

  Future<void> setUserStatus({
    required String userId,
    required String status,
    required String note,
  }) async {
    if ((status != 'ACTIVE' && status != 'SUSPENDED') ||
        note.trim().isEmpty ||
        note.trim().length > 500) {
      throw ArgumentError('Invalid account moderation request');
    }
    final response = await _client.put(
      '/api/admin/users/${Uri.encodeComponent(userId)}/status',
      data: {'status': status, 'note': note.trim()},
    );
    _requireSuccess(response.data, 'Invalid admin account moderation response');
  }

  Future<void> resolveReport(
    String reportId, {
    required String decision,
    String? note,
  }) async {
    if (decision != 'HIDE' && decision != 'DISMISS') {
      throw ArgumentError.value(decision, 'decision');
    }
    final response = await _client.post(
      '/api/admin/reports/${Uri.encodeComponent(reportId)}/resolve',
      data: {'decision': decision, if (note?.isNotEmpty == true) 'note': note},
    );
    _requireSuccess(response.data, 'Invalid admin moderation response');
  }

  Future<void> setContentVisibility({
    required String contentType,
    required String contentId,
    required String status,
  }) async {
    if ((contentType != 'POST' && contentType != 'COMMENT') ||
        (status != 'VISIBLE' && status != 'HIDDEN')) {
      throw ArgumentError('Invalid content moderation status');
    }
    final response = await _client.put(
      '/api/admin/content/$contentType/${Uri.encodeComponent(contentId)}/visibility',
      data: {'status': status},
    );
    _requireSuccess(response.data, 'Invalid admin moderation response');
  }

  static List<T> _list<T>(
    Object? value,
    T Function(Map<String, dynamic>) read,
    String message,
  ) {
    _requireSuccess(value, message);
    final data = (value as Map<String, dynamic>)['data'];
    if (data is! List) throw FormatException(message);
    return data
        .map((item) {
          if (item is! Map<String, dynamic>) throw FormatException(message);
          return read(item);
        })
        .toList(growable: false);
  }

  static void _requireSuccess(Object? value, String message) {
    if (value is! Map<String, dynamic> ||
        value['success'] != true ||
        !value.containsKey('data')) {
      throw FormatException(message);
    }
  }

  static String errorMessage(Object error) {
    if (error is DioException) {
      return switch (error.response?.statusCode) {
        401 => 'Sign in again to continue.',
        403 => 'This account is not authorized for administrator access.',
        404 => 'The item is no longer available.',
        409 =>
          'This action conflicts with the current account or content status.',
        _ => 'Unable to load the administrator dashboard.',
      };
    }
    if (error is FormatException) {
      return 'The server returned invalid dashboard data.';
    }
    return 'Unable to load the administrator dashboard.';
  }
}
