import '../../../../core/network/api_client.dart';
import '../models/patient_model.dart';

class PatientApiService {
  const PatientApiService(this._client);

  final ApiClient _client;

  Map<String, dynamic> _readData(dynamic body) {
    if (body is! Map<String, dynamic> ||
        body['success'] != true ||
        body['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid patient API response');
    }

    return body['data'] as Map<String, dynamic>;
  }

  Future<List<PatientModel>> getPatients() async {
    final response = await _client.get('/api/patients');
    final body = response.data;

    if (body is! Map<String, dynamic> ||
        body['success'] != true ||
        body['data'] is! List) {
      throw const FormatException('Invalid patient list response');
    }

    final records = body['data'] as List<dynamic>;

    return records
        .map((record) {
          if (record is! Map<String, dynamic>) {
            throw const FormatException('Invalid patient list item');
          }

          return PatientModel.fromJson(record);
        })
        .toList(growable: false);
  }

  Future<PatientModel> getPatient(String id) async {
    final response = await _client.get(
      '/api/patients/${Uri.encodeComponent(id)}',
    );

    return PatientModel.fromJson(_readData(response.data));
  }

  Future<PatientModel> createPatient(PatientInput input) async {
    final response = await _client.post('/api/patients', data: input.toJson());

    return PatientModel.fromJson(_readData(response.data));
  }

  Future<PatientModel> updatePatient(String id, PatientInput input) async {
    final response = await _client.patch(
      '/api/patients/${Uri.encodeComponent(id)}',
      data: input.toJson(),
    );

    return PatientModel.fromJson(_readData(response.data));
  }

  Future<void> deleteFamilyMember(String id) async {
    final response = await _client.delete(
      '/api/patients/${Uri.encodeComponent(id)}',
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['success'] != true ||
        body['data'] is! Map<String, dynamic> ||
        (body['data'] as Map<String, dynamic>)['id'] != id) {
      throw const FormatException('Invalid patient deletion response');
    }
  }
}
