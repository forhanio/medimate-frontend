import '../../../../core/network/api_client.dart';
import '../models/dose_schedule_model.dart';

class DoseScheduleApiService {
  const DoseScheduleApiService(this._client);
  final ApiClient _client;

  dynamic _unwrap(dynamic body) {
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw const FormatException('Invalid schedule API response');
    }
    return body['data'];
  }

  DoseScheduleModel _record(dynamic value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid dose schedule');
    }
    return DoseScheduleModel.fromJson(value);
  }

  Future<List<DoseScheduleModel>> list(String medicineId) async {
    final response = await _client.get(
      '/api/dose-schedules?medicine_id=${Uri.encodeQueryComponent(medicineId)}',
    );
    final data = _unwrap(response.data);
    if (data is! List) throw const FormatException('Invalid schedule list');
    return data.map(_record).toList(growable: false);
  }

  Future<DoseScheduleModel> getById(String id) async {
    final response = await _client.get(
      '/api/dose-schedules/${Uri.encodeComponent(id)}',
    );
    return _record(_unwrap(response.data));
  }

  Future<DoseScheduleModel> create(DoseScheduleInput input) async {
    final response = await _client.post(
      '/api/dose-schedules',
      data: input.toCreateJson(),
    );
    return _record(_unwrap(response.data));
  }

  Future<DoseScheduleModel> update(String id, DoseScheduleInput input) async {
    final response = await _client.patch(
      '/api/dose-schedules/${Uri.encodeComponent(id)}',
      data: input.toUpdateJson(),
    );
    return _record(_unwrap(response.data));
  }

  Future<DoseScheduleModel> deactivate(String id) async {
    final response = await _client.post(
      '/api/dose-schedules/${Uri.encodeComponent(id)}/deactivate',
    );
    return _record(_unwrap(response.data));
  }
}
