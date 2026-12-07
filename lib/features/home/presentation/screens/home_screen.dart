import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:medimate_app/features/education/medicine_video_screen.dart';
import 'package:medimate_app/features/reminders/data/push_device_service.dart';

import '../../../../core/network/api_client.dart';
import '../../../reminders/data/android_dose_notifications.dart';
import '../widgets/todays_doses_panel.dart';
import '../widgets/todays_dose_tracking_panel.dart';
import '../../../auth/data/services/auth_api_service.dart';

import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_routes.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../../auth/data/utils/auth_error_mapper.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.authService, this.authApiService});

  final FirebaseAuthService? authService;
  final AuthApiService? authApiService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final FirebaseAuthService _authService =
      widget.authService ?? FirebaseAuthService();

  late final AuthApiService _authApiService =
      widget.authApiService ??
      AuthApiService(ApiClient(authService: _authService));

  bool _isSigningOut = false;
  bool _isCheckingBackend = false;

  bool _isSyncingProfile = false;

  Future<void> _syncProfile() async {
    if (_isSyncingProfile) return;

    setState(() => _isSyncingProfile = true);

    try {
      await _authApiService.syncMe();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PostgreSQL profile synchronized successfully'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      String message = 'Unable to synchronize profile.';

      if (error is DioException) {
        switch (error.response?.statusCode) {
          case 401:
            message = 'Session expired. Please sign in again.';
          case 403:
            message = 'Email verification required.';
          case 409:
            message = 'Profile conflict. Please contact support.';
        }
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        setState(() => _isSyncingProfile = false);
      }
    }
  }

  Future<void> _verifyBackend() async {
    if (_isCheckingBackend) return;

    setState(() => _isCheckingBackend = true);

    try {
      final user = await _authApiService.getMe();

      if (!mounted) return;

      if (!user.emailVerified) {
        throw StateError('Email verification required');
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Backend authentication verified successfully'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      String message = 'Unable to verify backend connection.';

      if (error is DioException) {
        if (error.response?.statusCode == 401) {
          message = 'Session expired. Please sign in again.';
        } else if (error.response?.statusCode == 403) {
          message = 'Email verification required.';
        }
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        setState(() => _isCheckingBackend = false);
      }
    }
  }

  Future<void> _signOut() async {
    if (_isSigningOut) return;

    setState(() => _isSigningOut = true);

    try {
      if (PushDeviceService.enabled) {
        try {
          await PushDeviceService(_authService).remove();
        } catch (_) {
          // Network failures must not prevent Firebase sign-out.
        }
      }
      // Invalidate in-flight dose loads before clearing their alarms.
      await _authService.logout();
      try {
        await const AndroidDoseNotifications().clear();
      } catch (_) {
        // Logout must not be blocked by a notification subsystem failure.
      }
      if (!mounted) return;

      // The production auth notifier also receives
      // the sign-out event and redirects to login.
      context.go(AppRoutes.login);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AuthErrorMapper.message(error))));
    } finally {
      if (mounted) {
        setState(() => _isSigningOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('MediMate'),
        actions: [
          IconButton(
            tooltip: 'My Prescriptions',
            onPressed: () => context.push(AppRoutes.prescriptions),
            icon: const Icon(Icons.description_outlined),
          ),
          IconButton(
            tooltip: 'Sign Out',
            onPressed: _isSigningOut ? null : _signOut,
            icon: _isSigningOut
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.logout_outlined),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.medication_outlined,
                  size: 80,
                  color: colorScheme.primary,
                ),
                const SizedBox(height: 20),
                Text(
                  'Welcome to MediMate',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  'Your Medicine Management Companion',
                  style: Theme.of(context).textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                const SizedBox(width: 520, child: TodaysDosesPanel()),
                const SizedBox(height: 12),
                const SizedBox(width: 520, child: TodaysDoseTrackingPanel()),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _isCheckingBackend ? null : _verifyBackend,
                  icon: _isCheckingBackend
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_done_outlined),
                  label: Text(
                    _isCheckingBackend
                        ? 'Verifying connection...'
                        : 'Verify Backend Connection',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => context.push(AppRoutes.patients),
                  icon: const Icon(Icons.people_outline),
                  label: const Text('My Patients'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => context.push(AppRoutes.pharmacies),
                  icon: const Icon(Icons.local_pharmacy_outlined),
                  label: const Text('Find Pharmacies'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => context.push(AppRoutes.community),
                  icon: const Icon(Icons.forum_outlined),
                  label: const Text('Community'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => context.push(AppRoutes.profile),
                  icon: const Icon(Icons.account_circle_outlined),
                  label: const Text('My Profile'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => context.push(AppRoutes.family),
                  icon: const Icon(Icons.family_restroom),
                  label: const Text('My Family'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => context.push(AppRoutes.reports),
                  icon: const Icon(Icons.bar_chart_outlined),
                  label: const Text('Medication Reports'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => context.push(AppRoutes.healthAssistant),
                  icon: const Icon(Icons.health_and_safety_outlined),
                  label: const Text('AI Health Assistant'),
                ),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => const MedicineVideoScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.ondemand_video_outlined),
                  label: const Text('Medication education'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => context.push(AppRoutes.adminDashboard),
                  icon: const Icon(Icons.admin_panel_settings_outlined),
                  label: const Text('Admin Dashboard'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _isSyncingProfile ? null : _syncProfile,
                  icon: _isSyncingProfile
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.person_outline),
                  label: Text(
                    _isSyncingProfile
                        ? 'Synchronizing profile...'
                        : 'Sync My Profile',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
