import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/patients/data/services/patient_api_service.dart';
import 'package:medimate_app/features/patients/presentation/screens/patient_form_screen.dart';

class FakePatientAuth implements FirebaseAuthService {
  @override
  Future<String?> getIdToken() async => 'widget-test-token';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const testPatientId = '123e4567-e89b-42d3-a456-426614174000';

Map<String, dynamic> patientRecord({String name = 'Original Patient'}) {
  return {
    'id': testPatientId,
    'user_id': 'database-user-test',
    'display_name': name,
    'relationship': 'OTHER',
    'timezone': 'Asia/Dhaka',
    'date_of_birth': null,
    'allergies': null,
    'medical_conditions': null,
  };
}

PatientApiService createService({
  required void Function(
    RequestOptions options,
    RequestInterceptorHandler handler,
  )
  onRequest,
}) {
  final dio = Dio();

  dio.interceptors.add(InterceptorsWrapper(onRequest: onRequest));

  return PatientApiService(ApiClient(authService: FakePatientAuth(), dio: dio));
}

void respond(
  RequestOptions options,
  RequestInterceptorHandler handler, {
  required Map<String, dynamic> data,
}) {
  handler.resolve(
    Response<dynamic>(
      requestOptions: options,
      statusCode: 200,
      data: {'success': true, 'data': data},
    ),
  );
}

Future<GoRouter> openForm(
  WidgetTester tester,
  PatientApiService service, {
  bool editing = false,
}) async {
  // Give the widget test enough logical space to render
  // the complete patient form without lazy-list scrolling.
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1100, 2600);

  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final router = GoRouter(
    initialLocation: '/patients',
    routes: [
      GoRoute(
        path: '/patients',
        builder: (context, state) => Scaffold(
          body: Column(
            children: [
              const Text('Patient List Test Destination'),
              TextButton(
                onPressed: () => context.push('/patients/new'),
                child: const Text('Open Create Form'),
              ),
              TextButton(
                onPressed: () => context.push('/patients/$testPatientId/edit'),
                child: const Text('Open Edit Form'),
              ),
            ],
          ),
        ),
      ),
      GoRoute(
        path: '/patients/new',
        builder: (context, state) => PatientFormScreen(apiService: service),
      ),
      GoRoute(
        path: '/patients/:id/edit',
        builder: (context, state) => PatientFormScreen(
          patientId: state.pathParameters['id'],
          apiService: service,
        ),
      ),
    ],
  );

  await tester.pumpWidget(MaterialApp.router(routerConfig: router));

  await tester.pumpAndSettle();

  await tester.tap(find.text(editing ? 'Open Edit Form' : 'Open Create Form'));

  await tester.pumpAndSettle();

  return router;
}

Future<void> tapSave(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Save Patient');

  await tester.pumpAndSettle();

  expect(
    button,
    findsOneWidget,
    reason: 'Patient Form save button should be visible',
  );

  await tester.ensureVisible(button);
  await tester.pumpAndSettle();

  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('rejects empty display name', (tester) async {
    var requestCount = 0;

    final service = createService(
      onRequest: (options, handler) {
        requestCount++;
        respond(options, handler, data: patientRecord());
      },
    );

    final router = await openForm(tester, service);
    addTearDown(router.dispose);

    await tapSave(tester);

    expect(find.text('Display name is required'), findsOneWidget);
    expect(requestCount, 0);
  });

  testWidgets('creates a patient and returns to list', (tester) async {
    String? method;
    String? path;
    Map<String, dynamic>? sentBody;

    final service = createService(
      onRequest: (options, handler) {
        method = options.method;
        path = options.path;
        sentBody = Map<String, dynamic>.from(options.data as Map);

        respond(
          options,
          handler,
          data: patientRecord(name: 'Android Test Patient'),
        );
      },
    );

    final router = await openForm(tester, service);
    addTearDown(router.dispose);

    await tester.enterText(
      find.byType(TextFormField).first,
      'Android Test Patient',
    );

    await tapSave(tester);

    expect(method, 'POST');
    expect(path, '/api/patients');
    expect(sentBody?['display_name'], 'Android Test Patient');
    expect(sentBody?.containsKey('user_id'), isFalse);

    expect(find.text('Patient List Test Destination'), findsOneWidget);
  });

  testWidgets('loads and updates an existing patient', (tester) async {
    final methods = <String>[];
    Map<String, dynamic>? updateBody;

    final service = createService(
      onRequest: (options, handler) {
        methods.add(options.method);

        if (options.method == 'PATCH') {
          updateBody = Map<String, dynamic>.from(options.data as Map);
        }

        respond(
          options,
          handler,
          data: patientRecord(
            name: options.method == 'PATCH'
                ? 'Updated Patient'
                : 'Original Patient',
          ),
        );
      },
    );

    final router = await openForm(tester, service, editing: true);
    addTearDown(router.dispose);

    final nameField = tester.widget<TextFormField>(
      find.byType(TextFormField).first,
    );

    expect(nameField.controller?.text, 'Original Patient');

    await tester.enterText(find.byType(TextFormField).first, 'Updated Patient');

    await tapSave(tester);

    expect(methods, containsAllInOrder(['GET', 'PATCH']));
    expect(updateBody?['display_name'], 'Updated Patient');

    expect(find.text('Patient List Test Destination'), findsOneWidget);
  });

  testWidgets('shows a profile conflict error', (tester) async {
    final service = createService(
      onRequest: (options, handler) {
        handler.reject(
          DioException(
            requestOptions: options,
            response: Response<dynamic>(
              requestOptions: options,
              statusCode: 409,
              data: {'success': false, 'message': 'Profile conflict'},
            ),
            type: DioExceptionType.badResponse,
          ),
        );
      },
    );

    final router = await openForm(tester, service);
    addTearDown(router.dispose);

    await tester.enterText(find.byType(TextFormField).first, 'Duplicate Self');

    await tapSave(tester);

    expect(
      find.text('Profile conflict. A SELF profile may already exist.'),
      findsOneWidget,
    );

    expect(find.text('Add Patient'), findsOneWidget);
  });
}
