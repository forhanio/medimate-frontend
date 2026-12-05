import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/medicines/data/services/medicine_api_service.dart';
import 'package:medimate_app/features/medicines/presentation/screens/medicine_form_screen.dart';

class FakeFormAuthService implements FirebaseAuthService {
  @override
  Future<String?> getIdToken() async => 'form-test-token';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const patientId = '123e4567-e89b-42d3-a456-426614174000';
const medicineId = '123e4567-e89b-42d3-a456-426614174001';

Map<String, dynamic> medicineRecord() => {
  'id': medicineId,
  'patient_profile_id': patientId,
  'name': 'Synthetic Edit Medicine',
  'strength': '100 mg',
  'dosage_form': 'Tablet',
  'stock_quantity': '3.125',
  'refill_threshold': '5.000',
  'refill_needed': true,
  'stock_unit': 'tablets',
  'instructions': 'Synthetic QA only',
  'is_active': true,
};

MedicineApiService createFormService({
  required void Function(RequestOptions, RequestInterceptorHandler) onRequest,
}) {
  final dio = Dio();

  dio.interceptors.add(InterceptorsWrapper(onRequest: onRequest));

  return MedicineApiService(
    ApiClient(authService: FakeFormAuthService(), dio: dio),
  );
}

Future<void> mountForm(
  WidgetTester tester,
  MedicineApiService service, {
  String? editingId,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1100, 2000);

  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      home: MedicineFormScreen(
        patientId: patientId,
        medicineId: editingId,
        apiService: service,
      ),
    ),
  );

  await tester.pumpAndSettle();
}

void main() {
  testWidgets('invalid form does not send create request', (tester) async {
    var postCount = 0;

    final service = createFormService(
      onRequest: (options, handler) {
        if (options.method == 'POST') postCount++;

        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: {'success': true, 'data': medicineRecord()},
          ),
        );
      },
    );

    await mountForm(tester, service);

    final save = find.widgetWithText(FilledButton, 'Add Medicine');

    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.text('Medicine name is required.'), findsOneWidget);
    expect(find.text('Stock unit is required.'), findsOneWidget);
    expect(postCount, 0);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Synthetic Medicine',
    );
    await tester.enterText(find.byType(TextFormField).at(3), '3.1234');
    await tester.enterText(find.byType(TextFormField).at(5), 'tablets');

    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(
      find.text('Use 0–999999999.999 (up to 3 decimals).'),
      findsOneWidget,
    );
    expect(postCount, 0);
  });

  testWidgets('edit form loads existing medicine fields', (tester) async {
    String? requestedPath;

    final service = createFormService(
      onRequest: (options, handler) {
        requestedPath = options.path;

        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: {'success': true, 'data': medicineRecord()},
          ),
        );
      },
    );

    await mountForm(tester, service, editingId: medicineId);

    expect(requestedPath, '/api/medicines/$medicineId');
    expect(find.text('Edit Medicine'), findsOneWidget);

    final fields = tester
        .widgetList<TextFormField>(find.byType(TextFormField))
        .toList();

    expect(fields[0].controller!.text, 'Synthetic Edit Medicine');
    expect(fields[1].controller!.text, '100 mg');
    expect(fields[2].controller!.text, 'Tablet');
    expect(fields[3].controller!.text, '3.125');
    expect(fields[4].controller!.text, '5.000');
    expect(fields[5].controller!.text, 'tablets');
    expect(fields[6].controller!.text, 'Synthetic QA only');
  });

  testWidgets('create API failure preserves entered form values', (
    tester,
  ) async {
    var postCount = 0;

    final service = createFormService(
      onRequest: (options, handler) {
        if (options.method == 'POST') {
          postCount++;

          handler.reject(
            DioException(
              requestOptions: options,
              response: Response<dynamic>(
                requestOptions: options,
                statusCode: 503,
                data: {'success': false},
              ),
              type: DioExceptionType.badResponse,
            ),
          );
          return;
        }

        handler.resolve(
          Response<dynamic>(
            requestOptions: options,
            statusCode: 200,
            data: {'success': true, 'data': medicineRecord()},
          ),
        );
      },
    );

    await mountForm(tester, service);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Synthetic Retry Medicine',
    );
    await tester.enterText(find.byType(TextFormField).at(5), 'tablets');

    final save = find.widgetWithText(FilledButton, 'Add Medicine');

    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(postCount, 1);
    expect(
      find.text('Medicine service unavailable. Please retry.'),
      findsOneWidget,
    );

    final nameField = tester.widget<TextFormField>(
      find.byType(TextFormField).first,
    );

    expect(nameField.controller!.text, 'Synthetic Retry Medicine');
    expect(find.widgetWithText(FilledButton, 'Add Medicine'), findsOneWidget);
  });
}
