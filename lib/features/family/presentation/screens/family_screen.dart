import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../../patients/data/models/patient_model.dart';
import '../../../patients/data/services/patient_api_service.dart';

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key, this.apiService});
  final PatientApiService? apiService;

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  late final PatientApiService _api =
      widget.apiService ??
      PatientApiService(ApiClient(authService: FirebaseAuthService()));
  List<PatientModel> _members = const [];
  bool _loading = true;
  String? _error;
  String? _deletingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await _api.getPatients();
      if (!mounted) return;
      setState(
        () => _members = all.where((p) => p.relationship != 'SELF').toList(),
      );
    } catch (error) {
      if (!mounted) return;
      var message = 'Unable to load family members.';
      if (error is DioException) {
        switch (error.response?.statusCode) {
          case 401:
            message = 'Session expired. Sign in again.';
          case 403:
            message = 'Email verification required.';
          case 409:
            message = 'Sync your account on Home first.';
          case 503:
            message = 'Family service unavailable. Retry.';
        }
      }
      setState(() => _error = message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openForm(String route) async {
    final saved = await context.push<bool>(route);
    if (!mounted) return;
    if (saved == true) await _load();
  }

  Future<void> _deleteMember(PatientModel member) async {
    if (_deletingId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete family profile?'),
        content: Text(
          'Delete ${member.displayName}? Profiles with linked medicines, '
          'prescriptions, schedules, or history are protected and cannot be '
          'deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;

    setState(() => _deletingId = member.id);
    try {
      await _api.deleteFamilyMember(member.id);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Family profile deleted.')),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is DioException
          ? switch (error.response?.statusCode) {
              401 => 'Session expired. Sign in again.',
              403 => 'Email verification required.',
              404 => 'Family profile not found.',
              409 =>
                'This profile has linked medical records and cannot be deleted.',
              _ => 'Unable to delete family profile. Please retry.',
            }
          : 'Unable to delete family profile. Please retry.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Family'),
        actions: [
          IconButton(
            tooltip: 'Refresh Family',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(AppRoutes.newPatient),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add Family Member'),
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
                    FilledButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              ),
            )
          : _members.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.family_restroom, size: 56),
                    const SizedBox(height: 12),
                    const Text('No family members yet'),
                    const SizedBox(height: 8),
                    const Text(
                      'Create a patient profile with a family relationship. SELF profiles are shown under My Patients.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _load,
                      child: const Text('Refresh'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                itemCount: _members.length,
                itemBuilder: (context, index) {
                  final member = _members[index];
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.person_outline),
                      ),
                      title: Text(member.displayName),
                      subtitle: Text(
                        '${member.relationship} · ${member.timezone}',
                      ),
                      onTap: () => _openForm(AppRoutes.editPatient(member.id)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Manage Medicines',
                            onPressed: _deletingId != null
                                ? null
                                : () => context.push(
                                    AppRoutes.medicines(member.id),
                                  ),
                            icon: const Icon(Icons.medication_outlined),
                          ),
                          IconButton(
                            tooltip: 'Delete Family Member',
                            onPressed: _deletingId != null
                                ? null
                                : () => _deleteMember(member),
                            icon: Icon(
                              _deletingId == member.id
                                  ? Icons.hourglass_top
                                  : Icons.delete_outline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
