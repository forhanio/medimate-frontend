// Generated from the isolated staging Android Firebase configuration.
// Do not use this file for production builds.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class StagingFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (defaultTargetPlatform != TargetPlatform.android || kIsWeb) {
      throw UnsupportedError('Staging Firebase supports Android only');
    }
    return android;
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: "AIzaSyAIOA1tg1O4SePlBpt-CGnKXBSYccl9cco",
    appId: "1:444962232594:android:5db113dd2c4b188a3cfbcb",
    messagingSenderId: "444962232594",
    projectId: "medimate-staging-forhan",
    storageBucket: "medimate-staging-forhan.firebasestorage.app",
  );
}
