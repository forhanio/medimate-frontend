import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/doses/data/services/dose_schedule_api_service.dart';
import 'package:medimate_app/features/doses/data/services/dose_log_api_service.dart';

class FakeDoseAuth implements FirebaseAuthService {
  @override
  Future<String?> getIdToken() async => 'synthetic-dose-token';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const medicineId = '123e4567-e89b-42d3-a456-426614174001';
const scheduleId = '123e4567-e89b-42d3-a456-426614174002';

Map<String, dynamic> schedule() => {
  'id': scheduleId,
  'medicine_id': medicineId,
  'dose_amount': '1.000',
  'dose_unit': 'tablet',
  'scheduled_time': '08:00:00',
  'timezone': 'Asia/Dhaka',
  'frequency_type': 'DAILY',
  'days_of_week': null,
  'start_date': '2030-01-01',
  'end_date': null,
  'is_active': true,
};

ApiClient mockClient(void Function(RequestOptions) inspect, dynamic data) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        inspect(options);
        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: data,
          ),
        );
      },
    ),
  );
  return ApiClient(authService: FakeDoseAuth(), dio: dio);
}

void main() {
  test('list schedules sends medicine filter and auth header', () async {
    late RequestOptions captured;
    final client = mockClient((options) => captured = options, {
      'success': true,
      'data': [schedule()],
    });
    final records = await DoseScheduleApiService(client).list(medicineId);
    expect(records, hasLength(1));
    expect(captured.path, '/api/dose-schedules?medicine_id=$medicineId');
    expect(captured.headers['Authorization'], 'Bearer synthetic-dose-token');
  });

  test('deactivate uses POST not PATCH', () async {
    late RequestOptions captured;
    final client = mockClient((options) => captured = options, {
      'success': true,
      'data': schedule(),
    });
    await DoseScheduleApiService(client).deactivate(scheduleId);
    expect(captured.method, 'POST');
    expect(captured.path, '/api/dose-schedules/$scheduleId/deactivate');
  });

  test('record dose uses exact UTC milliseconds and no extra fields', () async {
    late RequestOptions captured;
    final client = mockClient((options) => captured = options, {
      'success': true,
      'data': {
        'id': scheduleId,
        'dose_schedule_id': scheduleId,
        'scheduled_for': '2030-01-02T02:00:00.000Z',
        'status': 'TAKEN',
        'taken_at': '2030-01-02T02:01:00.000Z',
      },
    });
    await DoseLogApiService(client).record(
      scheduleId: scheduleId,
      scheduledFor: DateTime.utc(2030, 1, 2, 2),
      status: 'TAKEN',
    );
    expect(captured.method, 'POST');
    expect(captured.path, '/api/dose-schedules/$scheduleId/dose-logs');
    expect(captured.data, {
      'scheduled_for': '2030-01-02T02:00:00.000Z',
      'status': 'TAKEN',
    });
    expect(captured.headers['Authorization'], 'Bearer synthetic-dose-token');
  });

  test('history rejects malformed envelope', () async {
    final client = mockClient((_) {}, {'success': true, 'data': {}});
    await expectLater(
      DoseLogApiService(client).history(scheduleId),
      throwsFormatException,
    );
  });
}
