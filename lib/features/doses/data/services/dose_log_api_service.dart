import '../../../../core/network/api_client.dart';
import '../models/dose_log_model.dart';

class DoseLogApiService {
  const DoseLogApiService(this._client);
  final ApiClient _client;

  dynamic _unwrap(dynamic body) {
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw const FormatException('Invalid dose log API response');
    }
    return body['data'];
  }

  DoseLogModel _record(dynamic data) {
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Invalid dose log record');
    }
    return DoseLogModel.fromJson(data);
  }

  String _path(String id) =>
      '/api/dose-schedules/${Uri.encodeComponent(id)}/dose-logs';

  Future<List<DoseLogModel>> history(String scheduleId) async {
    final result = await _client.get(_path(scheduleId));
    final data = _unwrap(result.data);
    if (data is! List) throw const FormatException('Invalid dose history');
    return data.map(_record).toList(growable: false);
  }

  Future<DoseLogModel> record({
    required String scheduleId,
    required DateTime scheduledFor,
    required String status,
  }) async {
    if (!const {'TAKEN', 'MISSED', 'SKIPPED'}.contains(status)) {
      throw ArgumentError.value(status, 'status', 'Invalid dose outcome');
    }
    final response = await _client.post(
      _path(scheduleId),
      data: {
        'scheduled_for': doseOccurrenceUtc(scheduledFor),
        'status': status,
      },
    );
    return _record(_unwrap(response.data));
  }
}
