import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_routes.dart';
import '../../../../core/network/api_client.dart';
import '../../data/services/auth_api_service.dart';

import '../../data/services/firebase_auth_service.dart';
import '../../data/utils/auth_error_mapper.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  Timer? _usernameTimer;
  int _usernameRequestId = 0;
  bool _checkingUsername = false;
  bool? _usernameAvailable;
  String? _checkedUsername;
  String? _usernameStatus;
  late final AuthApiService _authApi = AuthApiService(
    ApiClient(authService: _authService),
  );
  static final _usernamePattern = RegExp(r'^[a-zA-Z0-9_]{3,50}$');

  void _usernameChanged(String raw) {
    _usernameTimer?.cancel();
    final id = ++_usernameRequestId;
    final username = raw.trim();
    setState(() {
      _checkedUsername = null;
      _usernameAvailable = null;
      _checkingUsername = false;
      _usernameStatus = null;
    });
    if (!_usernamePattern.hasMatch(username)) return;
    _usernameTimer = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted || id != _usernameRequestId) return;
      setState(() => _checkingUsername = true);
      try {
        final available = await _authApi.checkUsernameAvailability(username);
        if (!mounted || id != _usernameRequestId) return;
        setState(() {
          _checkedUsername = username;
          _usernameAvailable = available;
          _usernameStatus = available
              ? 'Username is available'
              : 'Username is taken';
        });
      } catch (error) {
        debugPrint('USERNAME_DEBUG_ERROR_TYPE: ${error.runtimeType}');
        if (error is DioException) {
          debugPrint(
            'USERNAME_DEBUG_HTTP_STATUS: ${error.response?.statusCode}',
          );
          debugPrint('USERNAME_DEBUG_DIO_TYPE: ${error.type}');
        }

        if (!mounted || id != _usernameRequestId) return;
        setState(
          () => _usernameStatus = 'Could not check username. Retry typing.',
        );
      } finally {
        if (mounted && id == _usernameRequestId) {
          setState(() => _checkingUsername = false);
        }
      }
    });
  }

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  late final FirebaseAuthService _authService = FirebaseAuthService();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _successMessage;

  @override
  void dispose() {
    _usernameTimer?.cancel();
    _usernameRequestId++;
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_isLoading || !_formKey.currentState!.validate()) {
      return;
    }

    final username = _usernameController.text.trim();
    if (_checkedUsername != username || _usernameAvailable != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Check an available username before registering.'),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _successMessage = null;
    });

    try {
      // Availability is advisory; the database unique index decides final ownership.
      if (!await _authApi.checkUsernameAvailability(username)) {
        if (!mounted) return;
        setState(() {
          _usernameAvailable = false;
          _usernameStatus = 'Username is taken';
        });
        return;
      }
      final credential = await _authService.register(
        email: _emailController.text,
        password: _passwordController.text,
      );

      // Firebase displayName temporarily carries the desired username across
      // email verification. PostgreSQL owns the final claimed username.
      await credential.user?.updateDisplayName(username);
      if (!mounted) return;

      context.go(AppRoutes.verifyEmail);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AuthErrorMapper.message(error))));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.person_add_alt_1,
                    size: 64,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Join MediMate',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _usernameController,
                    enabled: !_isLoading,
                    onChanged: _usernameChanged,
                    maxLength: 50,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixIcon: Icon(Icons.alternate_email),
                      helperText: '3–50 letters, numbers or underscores',
                    ),
                    validator: (value) =>
                        _usernamePattern.hasMatch((value ?? '').trim())
                        ? null
                        : 'Use 3–50 letters, numbers or underscores',
                  ),
                  if (_checkingUsername)
                    const LinearProgressIndicator()
                  else if (_usernameStatus != null)
                    Text(
                      _usernameStatus!,
                      style: TextStyle(
                        color: _usernameAvailable == true
                            ? Colors.green
                            : Theme.of(context).colorScheme.error,
                      ),
                    ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _emailController,
                    enabled: !_isLoading,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                    validator: (value) {
                      final email = value?.trim() ?? '';

                      if (email.isEmpty ||
                          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                              .hasMatch(email)) {
                        return 'Enter a valid email address';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordController,
                    enabled: !_isLoading,
                    obscureText: _obscurePassword,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.length < 8) {
                        return 'Use at least 8 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _confirmPasswordController,
                    enabled: !_isLoading,
                    obscureText: _obscurePassword,
                    decoration: const InputDecoration(
                      labelText: 'Confirm Password',
                      prefixIcon: Icon(Icons.lock_reset),
                    ),
                    validator: (value) {
                      if (value != _passwordController.text) {
                        return 'Passwords do not match';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _isLoading || _successMessage != null
                        ? null
                        : _register,
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Create Account'),
                  ),
                  if (_successMessage != null) ...[
                    const SizedBox(height: 20),
                    Text(_successMessage!, textAlign: TextAlign.center),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
