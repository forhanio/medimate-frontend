import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_routes.dart';
import '../../../../core/network/api_client.dart';
import '../../data/services/auth_api_service.dart';
import '../../data/services/firebase_auth_service.dart';
import '../../data/utils/auth_error_mapper.dart';

class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({
    super.key,
    this.authService,
    this.onVerificationRefreshed,
  });

  final FirebaseAuthService? authService;
  final VoidCallback? onVerificationRefreshed;

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  late final FirebaseAuthService _authService =
      widget.authService ?? FirebaseAuthService();

  bool _isLoading = false;
  bool _isVerified = false;
  late final AuthApiService _authApi = AuthApiService(
    ApiClient(authService: _authService),
  );

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _checkVerification() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      if (_authService.currentUser == null) {
        _showMessage('Please sign in to continue.');
        if (mounted) context.go(AppRoutes.login);
        return;
      }

      await _authService.reloadUser();

      if (!mounted) return;

      final verified = _authService.currentUser?.emailVerified == true;

      setState(() => _isVerified = verified);

      if (verified) {
        // Refresh the token so backend verified-email middleware sees the update.
        await _authService.currentUser!.getIdToken(true);
        await _authApi.syncMe();
        final pendingUsername = _authService.currentUser?.displayName?.trim();
        if (pendingUsername != null &&
            RegExp(r'^[a-zA-Z0-9_]{3,50}$').hasMatch(pendingUsername)) {
          await _authApi.claimUsername(pendingUsername);
        }
        if (!mounted) return;
        widget.onVerificationRefreshed?.call();
        if (!mounted) return;
      }

      _showMessage(
        verified
            ? 'Email verified successfully.'
            : 'Email is not verified yet. Please check your inbox.',
      );
    } catch (error) {
      _showMessage(AuthErrorMapper.message(error));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _resendVerification() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      await _authService.sendEmailVerification();

      _showMessage('Verification email requested. Please check your inbox.');
    } catch (error) {
      _showMessage(AuthErrorMapper.message(error));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _signOut() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      await _authService.logout();

      if (mounted) context.go(AppRoutes.login);
    } catch (error) {
      _showMessage(AuthErrorMapper.message(error));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verify Email')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  _isVerified
                      ? Icons.verified_outlined
                      : Icons.mark_email_unread_outlined,
                  size: 72,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 24),
                Text(
                  _isVerified ? 'Email Verified' : 'Check Your Email',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(
                  _isVerified
                      ? 'Your email is verified. '
                            'Secure account access will be enabled '
                            'after authentication routing is configured.'
                      : 'Open the verification link sent to '
                            'your email, then return here to '
                            'check your verification status.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                if (!_isVerified) ...[
                  FilledButton(
                    onPressed: _isLoading ? null : _checkVerification,
                    child: const Text('I Have Verified My Email'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _isLoading ? null : _resendVerification,
                    child: const Text('Resend Verification Email'),
                  ),
                ],
                const SizedBox(height: 12),
                if (_isVerified) ...[
                  FilledButton(
                    onPressed: _isLoading ? null : _checkVerification,
                    child: const Text('Complete Account Setup / Retry'),
                  ),
                ],
                TextButton(
                  onPressed: _isLoading ? null : _signOut,
                  child: const Text('Sign Out'),
                ),
                if (_isLoading) ...[
                  const SizedBox(height: 16),
                  const Center(child: CircularProgressIndicator()),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
