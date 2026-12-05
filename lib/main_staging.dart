import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'core/routing/app_router.dart';
import 'core/routing/auth_route_notifier.dart';
import 'features/auth/data/services/firebase_auth_service.dart';
import 'firebase_options_staging.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  if (!isAndroid) {
    runApp(const _UnsupportedPlatformApp());
    return;
  }

  await Firebase.initializeApp(options: StagingFirebaseOptions.currentPlatform);

  final authService = FirebaseAuthService();

  final authNotifier = AuthRouteNotifier(authService);

  final router = AppRouter.createRouter(authNotifier: authNotifier);

  runApp(MediMateApp(router: router));
}

class _UnsupportedPlatformApp extends StatelessWidget {
  const _UnsupportedPlatformApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'MediMate Firebase Authentication '
              'is currently configured for Android only.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
