import '../../../../core/network/api_client.dart';
import '../models/medicine_model.dart';

class MedicineApiService {
  const MedicineApiService(this._client);

  final ApiClient _client;

  Map<String, dynamic> _readRecord(dynamic response) {
    if (response is! Map<String, dynamic> ||
        response['success'] != true ||
        response['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid medicine API response');
    }

    return response['data'] as Map<String, dynamic>;
  }

  Future<List<MedicineModel>> getMedicines(String patientId) async {
    final response = await _client.get(
      '/api/medicines?patient_id=${Uri.encodeQueryComponent(patientId)}',
    );

    final body = response.data;

    if (body is! Map<String, dynamic> ||
        body['success'] != true ||
        body['data'] is! List) {
      throw const FormatException('Invalid medicine list response');
    }

    final records = body['data'] as List<dynamic>;

    return records
        .map((record) {
          if (record is! Map<String, dynamic>) {
            throw const FormatException('Invalid medicine record');
          }

          return MedicineModel.fromJson(record);
        })
        .toList(growable: false);
  }

  Future<MedicineModel> getMedicine(String id) async {
    final response = await _client.get(
      '/api/medicines/${Uri.encodeComponent(id)}',
    );

    return MedicineModel.fromJson(_readRecord(response.data));
  }

  Future<MedicineModel> createMedicine(MedicineInput input) async {
    final response = await _client.post(
      '/api/medicines',
      data: input.toCreateJson(),
    );

    return MedicineModel.fromJson(_readRecord(response.data));
  }

  Future<MedicineModel> updateMedicine(String id, MedicineInput input) async {
    final response = await _client.patch(
      '/api/medicines/${Uri.encodeComponent(id)}',
      data: input.toUpdateJson(),
    );

    return MedicineModel.fromJson(_readRecord(response.data));
  }

  Future<MedicineModel> deactivateMedicine(String id) async {
    final response = await _client.patch(
      '/api/medicines/${Uri.encodeComponent(id)}/deactivate',
    );

    return MedicineModel.fromJson(_readRecord(response.data));
  }
}
