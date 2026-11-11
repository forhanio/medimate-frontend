import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../features/auth/data/services/firebase_auth_service.dart';

class AuthRouteNotifier extends ChangeNotifier {
  AuthRouteNotifier(this._authService) {
    _currentUser = _authService.currentUser;

    _subscription = _authService.authStateChanges.listen((user) {
      _currentUser = user;
      _isReady = true;
      notifyListeners();
    });
  }

  final FirebaseAuthService _authService;

  late final StreamSubscription<User?> _subscription;
  User? _currentUser;
  bool _isReady = false;

  bool get isReady => _isReady;

  bool get isSignedIn => _currentUser != null;

  bool get isEmailVerified => _currentUser?.emailVerified == true;

  void refresh() {
    _currentUser = _authService.currentUser;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
