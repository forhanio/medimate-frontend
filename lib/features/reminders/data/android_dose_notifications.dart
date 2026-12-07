import 'dart:io';

import 'package:flutter/services.dart';

import '../domain/notification_sync_plan.dart';

/// Native Android AlarmManager adapter. No third-party Flutter dependency.
/// On other platforms the adapter is intentionally inert.
class AndroidReminderStatus {
  const AndroidReminderStatus({
    required this.enabled,
    required this.scheduled,
    this.exact = false,
  });

  final bool enabled;
  final int scheduled;
  final bool exact;
}

class AndroidDoseNotifications {
  const AndroidDoseNotifications({bool? isAndroid})
    : _isAndroidOverride = isAndroid;

  final bool? _isAndroidOverride;

  bool get _isAndroid => _isAndroidOverride ?? Platform.isAndroid;
  bool get isSupported => _isAndroid;

  static const MethodChannel _channel = MethodChannel(
    'medimate/dose_reminders',
  );

  Future<AndroidReminderStatus> permissionStatus() async {
    if (!_isAndroid) {
      return const AndroidReminderStatus(enabled: false, scheduled: 0);
    }
    final result = await _channel.invokeMapMethod<String, Object?>(
      'permissionStatus',
    );
    if (result == null ||
        result['enabled'] is! bool ||
        result['scheduled'] is! int ||
        result['exact'] is! bool) {
      throw const FormatException('Invalid notification status');
    }
    final scheduled = result['scheduled']! as int;
    if (scheduled < 0 || scheduled > 32) {
      throw const FormatException('Invalid scheduled notification count');
    }
    return AndroidReminderStatus(
      enabled: result['enabled']! as bool,
      scheduled: scheduled,
      exact: result['exact']! as bool,
    );
  }

  Future<bool> requestPermission() async {
    if (!_isAndroid) return false;
    return await _channel.invokeMethod<bool>('requestPermission') ?? false;
  }

  Future<void> requestExactAlarmAccess() async {
    if (!_isAndroid) return;
    await _channel.invokeMethod<void>('requestExactAlarmAccess');
  }

  Future<int> synchronize(
    List<DoseNotification> desired, {
    required String owner,
  }) async {
    if (!_isAndroid) return 0;
    final items = desired
        .map(
          (entry) => <String, Object>{
            'id': entry.id,
            'at': entry.whenUtc.millisecondsSinceEpoch,
          },
        )
        .toList(growable: false);
    return await _channel.invokeMethod<int>('synchronize', <String, Object>{
          'owner': owner,
          'alarms': items,
        }) ??
        0;
  }

  Future<int> synchronizeRefillAlerts({
    required String owner,
    required String patientId,
    required List<String> medicineIds,
  }) async {
    if (!_isAndroid) return 0;
    if (owner.trim().isEmpty || patientId.trim().isEmpty) {
      throw ArgumentError('Refill alerts require an owner and patient');
    }
    return await _channel.invokeMethod<int>(
          'synchronizeRefillAlerts',
          <String, Object>{
            'owner': owner,
            'patientId': patientId,
            'medicineIds': medicineIds,
          },
        ) ??
        0;
  }

  Future<void> clear() async {
    if (!_isAndroid) return;
    await _channel.invokeMethod<void>('clear');
  }
}
