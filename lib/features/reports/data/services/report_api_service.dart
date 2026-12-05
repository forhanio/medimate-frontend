import '../../../../core/network/api_client.dart';
import '../models/report_outcomes_model.dart';

class ReportApiService {
  const ReportApiService(this._client);
  final ApiClient _client;

  Future<ReportOutcomesModel> getOutcomes({
    required String patientId,
    required String from,
    required String to,
  }) async {
    final parameters = Uri(
      queryParameters: {'patient_id': patientId, 'from': from, 'to': to},
    ).query;
    final result = await _client.get('/api/reports/outcomes?$parameters');
    final body = result.data;
    if (body is! Map<String, dynamic> ||
        body['success'] != true ||
        body['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid report API response');
    }
    return ReportOutcomesModel.fromJson(body['data'] as Map<String, dynamic>);
  }
}
