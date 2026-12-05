import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:medimate_app/core/routing/app_routes.dart';
import 'package:medimate_app/features/family/presentation/screens/family_screen.dart';
import 'package:medimate_app/features/patients/data/models/patient_model.dart';
import 'package:medimate_app/features/patients/data/services/patient_api_service.dart';

class FakeFamilyPatientApi implements PatientApiService {
  FakeFamilyPatientApi(this.members, {this.deleteError});

  List<PatientModel> members;
  final Object? deleteError;
  final List<String> deletedIds = [];
  int loadCount = 0;

  @override
  Future<List<PatientModel>> getPatients() async {
    loadCount++;
    return members;
  }

  @override
  Future<void> deleteFamilyMember(String id) async {
    if (deleteError != null) throw deleteError!;
    deletedIds.add(id);
    members = members.where((member) => member.id != id).toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

PatientModel familyMember(
  String id, {
  String relationship = 'CHILD',
  String displayName = 'Family Member',
}) => PatientModel(
  id: id,
  userId: 'owner',
  displayName: displayName,
  relationship: relationship,
  timezone: 'Asia/Dhaka',
);

void main() {
  testWidgets('shows managed profiles but excludes the SELF profile', (
    tester,
  ) async {
    final api = FakeFamilyPatientApi([
      familyMember('self', relationship: 'SELF', displayName: 'Account Owner'),
      familyMember('child-1', displayName: 'Child'),
    ]);

    await tester.pumpWidget(MaterialApp(home: FamilyScreen(apiService: api)));
    await tester.pumpAndSettle();

    expect(find.text('Child'), findsOneWidget);
    expect(find.text('Account Owner'), findsNothing);
  });

  testWidgets('confirms deletion and refreshes the family list', (
    tester,
  ) async {
    final api = FakeFamilyPatientApi([familyMember('child-1')]);

    await tester.pumpWidget(MaterialApp(home: FamilyScreen(apiService: api)));
    await tester.pumpAndSettle();

    expect(find.text('Family Member'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete Family Member'));
    await tester.pumpAndSettle();
    expect(find.text('Delete family profile?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(api.deletedIds, ['child-1']);
    expect(find.text('No family members yet'), findsOneWidget);
  });

  testWidgets('adds and edits family profiles through the patient form route', (
    tester,
  ) async {
    final api = FakeFamilyPatientApi([familyMember('child-1')]);
    final router = GoRouter(
      initialLocation: AppRoutes.family,
      routes: [
        GoRoute(
          path: AppRoutes.family,
          builder: (_, _) => FamilyScreen(apiService: api),
        ),
        GoRoute(
          path: AppRoutes.newPatient,
          builder: (context, _) => Scaffold(
            appBar: AppBar(title: const Text('New profile form')),
            body: TextButton(
              onPressed: () {
                api.members = [
                  ...api.members,
                  familyMember('child-2', displayName: 'New Child'),
                ];
                context.pop(true);
              },
              child: const Text('Save profile'),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.editPatientPattern,
          builder: (context, state) {
            final id = state.pathParameters['id']!;
            return Scaffold(
              appBar: AppBar(title: Text('Edit profile $id')),
              body: TextButton(
                onPressed: () {
                  api.members = [
                    for (final member in api.members)
                      if (member.id == id)
                        familyMember(id, displayName: 'Updated Child')
                      else
                        member,
                  ];
                  context.pop(true);
                },
                child: const Text('Save profile'),
              ),
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(api.loadCount, 1);

    await tester.tap(find.text('Add Family Member'));
    await tester.pumpAndSettle();
    expect(find.text('New profile form'), findsOneWidget);
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();

    expect(find.text('New Child'), findsOneWidget);
    expect(api.loadCount, 2);

    await tester.tap(find.text('Family Member'));
    await tester.pumpAndSettle();
    expect(find.text('Edit profile child-1'), findsOneWidget);
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();

    expect(find.text('Updated Child'), findsOneWidget);
    expect(api.loadCount, 3);
  });

  testWidgets('explains that linked medical history prevents deletion', (
    tester,
  ) async {
    final requestOptions = RequestOptions(path: '/api/patients/child-1');
    final api = FakeFamilyPatientApi(
      [familyMember('child-1')],
      deleteError: DioException(
        requestOptions: requestOptions,
        response: Response<dynamic>(
          requestOptions: requestOptions,
          statusCode: 409,
        ),
      ),
    );

    await tester.pumpWidget(MaterialApp(home: FamilyScreen(apiService: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete Family Member'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'This profile has linked medical records and cannot be deleted.',
      ),
      findsOneWidget,
    );
    expect(api.deletedIds, isEmpty);
    expect(find.text('Family Member'), findsOneWidget);
  });
}
