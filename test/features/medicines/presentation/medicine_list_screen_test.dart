import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/medicines/data/models/medicine_model.dart';
import 'package:medimate_app/features/medicines/data/services/medicine_api_service.dart';
import 'package:medimate_app/features/medicines/presentation/screens/medicine_list_screen.dart';
import 'package:medimate_app/features/reminders/data/refill_alert_sync_service.dart';

class FakeMedicineAuthService implements FirebaseAuthService {
  @override
  Future<String?> getIdToken() async => 'medicine-widget-token';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeRefillAlertSyncService extends RefillAlertSyncService {
  FakeRefillAlertSyncService() : super();

  final syncedPatients = <String>[];
  final syncedMedicineIds = <String>[];

  @override
  Future<int> synchronize({
    required String patientId,
    required Iterable<MedicineModel> medicines,
  }) async {
    syncedPatients.add(patientId);
    syncedMedicineIds.addAll(medicines.map((medicine) => medicine.id));
    return 0;
  }
}

const patientId = '123e4567-e89b-42d3-a456-426614174000';

Map<String, dynamic> medicineRecord({
  required String id,
  required String name,
  required bool active,
  String stock = '3.125',
}) => {
  'id': id,
  'patient_profile_id': patientId,
  'name': name,
  'strength': '100 mg',
  'dosage_form': 'Tablet',
  'stock_quantity': stock,
  'refill_threshold': null,
  'refill_needed': false,
  'stock_unit': 'tablets',
  'instructions': null,
  'is_active': active,
};

MedicineApiService createMockService({
  required void Function(RequestOptions, RequestInterceptorHandler) onRequest,
}) {
  final dio = Dio();

  dio.interceptors.add(InterceptorsWrapper(onRequest: onRequest));

  return MedicineApiService(
    ApiClient(authService: FakeMedicineAuthService(), dio: dio),
  );
}

void respondWithList(
  RequestOptions options,
  RequestInterceptorHandler handler,
  List<Map<String, dynamic>> medicines,
) {
  handler.resolve(
    Response<dynamic>(
      requestOptions: options,
      statusCode: 200,
      data: {'success': true, 'data': medicines},
    ),
  );
}

void rejectRequest(
  RequestOptions options,
  RequestInterceptorHandler handler,
  int statusCode,
) {
  handler.reject(
    DioException(
      requestOptions: options,
      response: Response<dynamic>(
        requestOptions: options,
        statusCode: statusCode,
        data: {'success': false, 'message': 'Test API error'},
      ),
      type: DioExceptionType.badResponse,
    ),
  );
}

Future<void> mountMedicineList(
  WidgetTester tester,
  MedicineApiService service, {
  RefillAlertSyncService? refillAlertSyncService,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1000, 1600);

  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      home: MedicineListScreen(
        patientId: patientId,
        apiService: service,
        refillAlertSyncService: refillAlertSyncService,
      ),
    ),
  );

  await tester.pumpAndSettle();
}

void main() {
  testWidgets('displays owned medicines, stock and active status', (
    tester,
  ) async {
    String? requestedPath;
    String? authorization;

    final service = createMockService(
      onRequest: (options, handler) {
        requestedPath = options.path;
        authorization = options.headers['Authorization'] as String?;

        respondWithList(options, handler, [
          medicineRecord(
            id: 'medicine-active',
            name: 'Synthetic Active Medicine',
            active: true,
          ),
          medicineRecord(
            id: 'medicine-inactive',
            name: 'Synthetic Inactive Medicine',
            active: false,
            stock: '2.000',
          ),
        ]);
      },
    );

    await mountMedicineList(tester, service);

    expect(requestedPath, '/api/medicines?patient_id=$patientId');
    expect(authorization, 'Bearer medicine-widget-token');

    expect(find.text('Synthetic Active Medicine'), findsOneWidget);
    expect(find.text('Synthetic Inactive Medicine'), findsOneWidget);

    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Inactive'), findsOneWidget);

    expect(find.textContaining('3.125 tablets'), findsOneWidget);
    expect(find.textContaining('2 tablets'), findsOneWidget);
  });

  testWidgets('shows empty state for no medicines', (tester) async {
    final service = createMockService(
      onRequest: (options, handler) {
        respondWithList(options, handler, []);
      },
    );

    await mountMedicineList(tester, service);

    expect(find.text('No medicines yet'), findsOneWidget);
    expect(
      find.text('Medicines for this patient will appear here.'),
      findsOneWidget,
    );
    expect(find.text('Refresh'), findsOneWidget);
  });

  testWidgets('shows refill guidance only for medicines flagged as low stock', (
    tester,
  ) async {
    final refillAlerts = FakeRefillAlertSyncService();
    final service = createMockService(
      onRequest: (options, handler) {
        respondWithList(options, handler, [
          {
            ...medicineRecord(
              id: 'low-stock',
              name: 'Low Stock Medicine',
              active: true,
              stock: '2.000',
            ),
            'refill_threshold': '2.000',
            'refill_needed': true,
          },
          {
            ...medicineRecord(
              id: 'sufficient-stock',
              name: 'Sufficient Stock Medicine',
              active: true,
              stock: '3.000',
            ),
            'refill_threshold': '2.000',
            'refill_needed': false,
          },
        ]);
      },
    );

    await mountMedicineList(
      tester,
      service,
      refillAlertSyncService: refillAlerts,
    );

    expect(
      find.text('Refill needed: stock is at or below 2.000 tablets.'),
      findsOneWidget,
    );
    expect(find.text('Low Stock Medicine'), findsOneWidget);
    expect(find.text('Sufficient Stock Medicine'), findsOneWidget);
    expect(refillAlerts.syncedPatients, [patientId]);
    expect(refillAlerts.syncedMedicineIds, ['low-stock', 'sufficient-stock']);
  });

  testWidgets('shows access error for HTTP 404', (tester) async {
    final service = createMockService(
      onRequest: (options, handler) {
        rejectRequest(options, handler, 404);
      },
    );

    await mountMedicineList(tester, service);

    expect(find.text('Patient not found or access denied.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('retries after a temporary API failure', (tester) async {
    var requestCount = 0;

    final service = createMockService(
      onRequest: (options, handler) {
        requestCount++;

        if (requestCount == 1) {
          rejectRequest(options, handler, 503);
          return;
        }

        respondWithList(options, handler, [
          medicineRecord(
            id: 'medicine-after-retry',
            name: 'Medicine Loaded After Retry',
            active: true,
          ),
        ]);
      },
    );

    await mountMedicineList(tester, service);

    expect(requestCount, 1);
    expect(
      find.text('Medicine service is unavailable. Please retry.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(requestCount, 2);
    expect(find.text('Medicine Loaded After Retry'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('deactivate confirmation cancellation sends no PATCH', (
    tester,
  ) async {
    var patchCount = 0;

    final service = createMockService(
      onRequest: (options, handler) {
        if (options.method == 'PATCH') {
          patchCount++;
        }

        respondWithList(options, handler, [
          medicineRecord(
            id: 'test-cancel-medicine',
            name: 'Medicine Cancel Test',
            active: true,
          ),
        ]);
      },
    );

    await mountMedicineList(tester, service);

    await tester.tap(find.text('Deactivate'));
    await tester.pumpAndSettle();

    expect(find.text('Deactivate Medicine?'), findsOneWidget);
    expect(find.textContaining('Medicine Cancel Test'), findsWidgets);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(patchCount, 0);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Deactivate Medicine?'), findsNothing);
  });

  testWidgets('confirmed deactivation refreshes inactive medicine', (
    tester,
  ) async {
    var patchCount = 0;
    var getCount = 0;
    var isActive = true;
    String? patchPath;

    final service = createMockService(
      onRequest: (options, handler) {
        if (options.method == 'PATCH') {
          patchCount++;
          patchPath = options.path;
          isActive = false;

          handler.resolve(
            Response<dynamic>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'success': true,
                'data': medicineRecord(
                  id: 'test-deactivate-medicine',
                  name: 'Medicine Deactivate Test',
                  active: false,
                ),
              },
            ),
          );
          return;
        }

        getCount++;

        respondWithList(options, handler, [
          medicineRecord(
            id: 'test-deactivate-medicine',
            name: 'Medicine Deactivate Test',
            active: isActive,
          ),
        ]);
      },
    );

    await mountMedicineList(tester, service);

    expect(find.text('Active'), findsOneWidget);
    expect(getCount, 1);

    await tester.tap(find.text('Deactivate'));
    await tester.pumpAndSettle();

    expect(find.text('Deactivate Medicine?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Deactivate'));
    await tester.pumpAndSettle();

    expect(patchCount, 1);
    expect(patchPath, '/api/medicines/test-deactivate-medicine/deactivate');
    expect(getCount, 2);

    expect(find.text('Inactive'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Deactivate'), findsNothing);
    expect(find.text('Medicine deactivated successfully.'), findsOneWidget);
  });
}
