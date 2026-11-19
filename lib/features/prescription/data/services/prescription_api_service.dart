import '../../../../core/network/api_client.dart';
import '../models/prescription_model.dart';

class PrescriptionApiService {
  const PrescriptionApiService(this._client);

  final ApiClient _client;

  Future<List<PrescriptionModel>> getPrescriptions({
    required String patientId,
  }) async {
    if (patientId.trim().isEmpty) {
      throw ArgumentError.value(patientId, 'patientId');
    }

    final response = await _client.get(
      '/api/prescriptions?patient_id=${Uri.encodeQueryComponent(patientId)}',
    );

    final body = _responseBody(response.data);

    if (body['success'] != true || body['data'] is! List) {
      throw const FormatException('Invalid prescription list response');
    }

    final records = body['data'] as List<dynamic>;

    return records
        .map((record) {
          return PrescriptionModel.fromJson(_record(record));
        })
        .toList(growable: false);
  }

  Future<PrescriptionModel> getPrescription(String prescriptionId) async {
    if (prescriptionId.trim().isEmpty) {
      throw ArgumentError.value(prescriptionId, 'prescriptionId');
    }

    final response = await _client.get(
      '/api/prescriptions/${Uri.encodeComponent(prescriptionId)}',
    );

    final body = _responseBody(response.data);

    if (body['success'] != true) {
      throw const FormatException('Invalid prescription details response');
    }

    return PrescriptionModel.fromJson(_record(body['data']));
  }

  static Map<String, dynamic> _responseBody(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid prescription API response');
    }

    return value;
  }

  static Map<String, dynamic> _record(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid prescription record');
    }

    return value;
  }
}
