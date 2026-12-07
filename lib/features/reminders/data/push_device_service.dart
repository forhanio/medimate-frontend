import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

import '../../../core/network/api_client.dart';
import '../../auth/data/services/firebase_auth_service.dart';

class PushDeviceService {
  PushDeviceService(this._auth);

  static const enabled = bool.fromEnvironment('MEDIMATE_PUSH_ENABLED');
  static const _path = '/api/notifications/device';
  static const _timeout = Duration(seconds: 15);
  final FirebaseAuthService _auth;

  Future<String> _installationAfter(
    Stream<String> events,
    Future<void> Function() trigger,
  ) async {
    final registration = StreamIterator(events);
    try {
      final results = await Future.wait([
        registration.moveNext(),
        trigger().then((_) => true),
      ], eagerError: true).timeout(_timeout);
      if (!results.first) throw StateError('Firebase registration closed');
      return registration.current;
    } finally {
      await registration.cancel();
    }
  }

  Future<void> register() async {
    final owner = _auth.currentUser?.uid;
    if (owner == null) throw StateError('Sign in before enabling push');
    final messaging = FirebaseMessaging.instance;
    final permission = await messaging.requestPermission();
    if (permission.authorizationStatus != AuthorizationStatus.authorized) {
      throw StateError('Notification permission is required');
    }
    try {
      final installation = await _installationAfter(
        messaging.onRegistered,
        messaging.register,
      );
      if (_auth.currentUser?.uid != owner) throw StateError('Account changed');
      await ApiClient(authService: _auth)
          .post(_path, data: {'token': installation});
      if (_auth.currentUser?.uid != owner) throw StateError('Account changed');
      await messaging.setAutoInitEnabled(true);
    } catch (_) {
      await messaging.setAutoInitEnabled(false);
      await messaging.unregister().timeout(_timeout);
      rethrow;
    }
  }

  Future<void> remove() async {
    final messaging = FirebaseMessaging.instance;
    if (!messaging.isAutoInitEnabled) return;
    await messaging.setAutoInitEnabled(false);
    final installation = await _installationAfter(
      messaging.onUnregistered,
      messaging.unregister,
    );
    await ApiClient(authService: _auth)
        .post('$_path/remove', data: {'token': installation});
  }
}
