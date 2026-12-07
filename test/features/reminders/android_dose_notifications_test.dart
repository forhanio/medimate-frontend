import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/reminders/data/android_dose_notifications.dart';
import 'package:medimate_app/features/reminders/domain/notification_sync_plan.dart';

const _reminderChannel = MethodChannel('medimate/dose_reminders');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(_reminderChannel, null);
  });

  test('reads validated Android permission and schedule status', () async {
    messenger.setMockMethodCallHandler(_reminderChannel, (call) async {
      expect(call.method, 'permissionStatus');
      return {'enabled': true, 'scheduled': 3, 'exact': true};
    });

    final status = await const AndroidDoseNotifications(isAndroid: true)
        .permissionStatus();

    expect(status.enabled, isTrue);
    expect(status.scheduled, 3);
    expect(status.exact, isTrue);
  });

  test('rejects invalid Android schedule status', () async {
    messenger.setMockMethodCallHandler(
      _reminderChannel,
      (_) async => {'enabled': true, 'scheduled': 33, 'exact': false},
    );

    await expectLater(
      const AndroidDoseNotifications(isAndroid: true).permissionStatus(),
      throwsA(isA<FormatException>()),
    );
  });

  test('opens Android exact alarm settings only on explicit request', () async {
    messenger.setMockMethodCallHandler(_reminderChannel, (call) async {
      expect(call.method, 'requestExactAlarmAccess');
      return null;
    });

    await const AndroidDoseNotifications(isAndroid: true)
        .requestExactAlarmAccess();
  });

  test('sends bounded alarm data to the native bridge', () async {
    final whenUtc = DateTime.utc(2026, 12, 6, 8);
    final notification = DoseNotification(
      id: 42,
      scheduleId: 'schedule-1',
      whenUtc: whenUtc,
    );
    messenger.setMockMethodCallHandler(_reminderChannel, (call) async {
      expect(call.method, 'synchronize');
      expect(call.arguments, {
        'owner': 'firebase-user-1',
        'alarms': [
          {'id': 42, 'at': whenUtc.millisecondsSinceEpoch},
        ],
      });
      return 1;
    });

    final scheduled = await const AndroidDoseNotifications(isAndroid: true)
        .synchronize([notification], owner: 'firebase-user-1');

    expect(scheduled, 1);
  });

  test('sends patient-scoped refill alerts without medicine details', () async {
    messenger.setMockMethodCallHandler(_reminderChannel, (call) async {
      expect(call.method, 'synchronizeRefillAlerts');
      expect(call.arguments, {
        'owner': 'firebase-user-1',
        'patientId': 'patient-1',
        'medicineIds': ['medicine-1'],
      });
      return 1;
    });

    final scheduled = await const AndroidDoseNotifications(isAndroid: true)
        .synchronizeRefillAlerts(
          owner: 'firebase-user-1',
          patientId: 'patient-1',
          medicineIds: ['medicine-1'],
        );

    expect(scheduled, 1);
  });

  test('non-Android adapter is inert', () async {
    var methodCalled = false;
    messenger.setMockMethodCallHandler(_reminderChannel, (_) async {
      methodCalled = true;
      return null;
    });
    const adapter = AndroidDoseNotifications(isAndroid: false);

    expect(await adapter.permissionStatus(), isA<AndroidReminderStatus>());
    expect((await adapter.permissionStatus()).scheduled, 0);
    expect(await adapter.requestPermission(), isFalse);
    expect(await adapter.synchronize(const [], owner: 'user-1'), 0);
    await adapter.clear();
    expect(methodCalled, isFalse);
  });
}
