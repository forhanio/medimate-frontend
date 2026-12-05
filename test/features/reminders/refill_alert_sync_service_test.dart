import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/medicines/data/models/medicine_model.dart';
import 'package:medimate_app/features/reminders/data/android_dose_notifications.dart';
import 'package:medimate_app/features/reminders/data/refill_alert_sync_service.dart';

class MockFirebaseUser extends Mock implements User {}

class FakeFirebaseAuthService implements FirebaseAuthService {
  FakeFirebaseAuthService(this.currentUser);

  @override
  final User? currentUser;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _reminderChannel = MethodChannel('medimate/dose_reminders');

MedicineModel medicine(
  String id, {
  String patientId = 'patient-1',
  bool active = true,
  bool refillNeeded = true,
}) => MedicineModel(
  id: id,
  patientProfileId: patientId,
  name: 'Private medicine name',
  stockQuantity: '1.000',
  stockUnit: 'tablets',
  isActive: active,
  refillNeeded: refillNeeded,
  refillThreshold: '2.000',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(_reminderChannel, null);
  });

  test(
    'syncs only active low-stock medicines for the requested patient',
    () async {
      final user = MockFirebaseUser();
      when(() => user.uid).thenReturn('firebase-user-1');
      List<String>? sentIds;
      messenger.setMockMethodCallHandler(_reminderChannel, (call) async {
        sentIds = List<String>.from(
          (call.arguments as Map)['medicineIds'] as List,
        );
        return sentIds!.length;
      });

      final service = RefillAlertSyncService(
        authService: FakeFirebaseAuthService(user),
        notifications: const AndroidDoseNotifications(isAndroid: true),
      );
      final scheduled = await service.synchronize(
        patientId: 'patient-1',
        medicines: [
          medicine('low-stock'),
          medicine('inactive-low-stock', active: false),
          medicine('normal-stock', refillNeeded: false),
          medicine('other-patient', patientId: 'patient-2'),
        ],
      );

      expect(sentIds, ['low-stock']);
      expect(scheduled, 1);
    },
  );

  test('fails explicitly when Android alerts have no Firebase owner', () async {
    final service = RefillAlertSyncService(
      authService: FakeFirebaseAuthService(null),
      notifications: const AndroidDoseNotifications(isAndroid: true),
    );

    await expectLater(
      service.synchronize(patientId: 'patient-1', medicines: [medicine('low')]),
      throwsStateError,
    );
  });

  test('does not access Firebase on non-Android platforms', () async {
    final service = RefillAlertSyncService(
      notifications: const AndroidDoseNotifications(isAndroid: false),
    );

    expect(
      await service.synchronize(
        patientId: 'patient-1',
        medicines: [medicine('low')],
      ),
      0,
    );
  });
}
