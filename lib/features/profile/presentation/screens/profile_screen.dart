import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../../auth/presentation/screens/verify_phone_screen.dart';
import '../../../reminders/data/push_device_service.dart';
import '../../../reminders/presentation/widgets/push_device_panel.dart';
import '../../data/profile_api_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.apiService});
  final ProfileApiService? apiService;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final ProfileApiService _api =
      widget.apiService ??
      ProfileApiService(ApiClient(authService: FirebaseAuthService()));

  AccountIdentity? _identity;
  SyncedAccount? _account;
  String? _error;
  bool _loading = true;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  static String _message(Object error) {
    if (error is DioException) {
      switch (error.response?.statusCode) {
        case 401:
          return 'Session expired. Please sign in again.';
        case 403:
          return 'Email verification required.';
        case 409:
          return 'Account synchronization conflict.';
        case 503:
          return 'Account service is unavailable. Try again.';
      }
    }
    return 'Unable to load your account. Please retry.';
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final identity = await _api.getMe();
      if (!mounted) return;
      setState(() => _identity = identity);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _sync() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final account = await _api.syncMe();
      if (!mounted) return;
      setState(() {
        _account = account;
        _error = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile synchronized successfully')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_message(error))));
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          IconButton(
            tooltip: 'Refresh Profile',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const CircleAvatar(
                  radius: 36,
                  child: Icon(Icons.person_outline, size: 38),
                ),
                const SizedBox(height: 20),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        title: const Text('Email'),
                        subtitle: Text(_identity?.email ?? 'Not available'),
                      ),
                      ListTile(
                        title: const Text('Verification'),
                        subtitle: Text(
                          _identity?.emailVerified == true
                              ? 'Verified'
                              : 'Not verified',
                        ),
                      ),
                      if (_identity?.emailVerified == true)
                        ListTile(
                          title: const Text('Phone verification'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => const VerifyPhoneScreen(),
                            ),
                          ),
                        ),
                      if (_account != null) ...[
                        ListTile(
                          title: const Text('Database username'),
                          subtitle: Text(_account!.username),
                        ),
                        ListTile(
                          title: const Text('Database sync'),
                          subtitle: Text(
                            _account!.verified ? 'Synchronized' : 'Pending',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (PushDeviceService.enabled) const PushDevicePanel(),
                FilledButton.icon(
                  onPressed: _syncing ? null : _sync,
                  icon: _syncing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync),
                  label: Text(
                    _syncing ? 'Synchronizing...' : 'Sync My Profile',
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Account details are read-only. The database username is generated by the authentication system.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
    );
  }
}
