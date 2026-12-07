import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/home/data/todays_doses_loader.dart';
import 'package:medimate_app/features/reminders/data/android_dose_notifications.dart';
import 'package:mocktail/mocktail.dart';

class MockUser extends Mock implements User {}

class TestAuth extends Fake implements FirebaseAuthService {
  @override
  User? currentUser;

  @override
  Future<String?> getIdToken() async => 'test-token';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('medimate/dose_reminders');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'account switch discards an old dashboard load and alarm plan',
    () async {
      final owner = MockUser();
      final replacement = MockUser();
      when(() => owner.uid).thenReturn('initial-owner');
      when(() => replacement.uid).thenReturn('replacement-owner');
      final auth = TestAuth()..currentUser = owner;
      final requested = Completer<void>();
      final respond = Completer<void>();
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) async {
            expect(options.uri.path, '/api/patients');
            requested.complete();
            await respond.future;
            handler.resolve(
              Response(
                requestOptions: options,
                data: {'success': true, 'data': []},
              ),
            );
          },
        ),
      );
      var syncCalls = 0;
      messenger.setMockMethodCallHandler(channel, (_) async {
        syncCalls++;
        return 0;
      });
      final loader = TodaysDosesLoader(
        authService: auth,
        client: ApiClient(authService: auth, dio: dio),
        notifications: const AndroidDoseNotifications(isAndroid: true),
      );

      final result = loader.load();
      final assertion = expectLater(result, throwsStateError);
      await requested.future;
      auth.currentUser = replacement;
      respond.complete();
      await assertion;

      expect(syncCalls, 0);
    },
  );
}
