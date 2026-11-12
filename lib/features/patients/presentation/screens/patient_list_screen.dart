import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/models/patient_model.dart';
import '../../data/services/patient_api_service.dart';

class PatientListScreen extends StatefulWidget {
  const PatientListScreen({super.key, this.apiService});

  final PatientApiService? apiService;

  @override
  State<PatientListScreen> createState() => _PatientListScreenState();
}

class _PatientListScreenState extends State<PatientListScreen> {
  late final PatientApiService _apiService =
      widget.apiService ??
      PatientApiService(ApiClient(authService: FirebaseAuthService()));

  bool _isLoading = true;
  String? _errorMessage;
  List<PatientModel> _patients = const [];

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  Future<void> _loadPatients() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final patients = await _apiService.getPatients();

      if (!mounted) return;

      setState(() {
        _patients = patients;
      });
    } catch (error) {
      if (!mounted) return;

      String message = 'Unable to load patient profiles.';

      if (error is DioException) {
        switch (error.response?.statusCode) {
          case 401:
            message = 'Session expired. Please sign in again.';
          case 403:
            message = 'Email verification is required.';
          case 409:
            message = 'Synchronize your account on the Home screen first.';
          case 503:
            message = 'Patient service is unavailable. Please retry.';
        }
      }

      setState(() {
        _errorMessage = message;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _openForm(String path) async {
    final saved = await context.push<bool>(path);

    if (!mounted) return;

    if (saved == true) {
      await _loadPatients();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Patients'),
        actions: [
          IconButton(
            tooltip: 'Refresh Patients',
            onPressed: _isLoading ? null : _loadPatients,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isLoading ? null : () => _openForm(AppRoutes.newPatient),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add Patient'),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 16),
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _loadPatients,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_patients.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.people_outline, size: 64),
              const SizedBox(height: 16),
              Text(
                'No patient profiles yet',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Your patient profiles will appear here.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _loadPatients,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadPatients,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _patients.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final patient = _patients[index];

          return Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              onTap: () => _openForm(AppRoutes.editPatient(patient.id)),
              title: Text(patient.displayName),
              trailing: IconButton(
                tooltip: 'Manage Medicines',
                icon: const Icon(Icons.medication_outlined),
                onPressed: () => _openForm(AppRoutes.medicines(patient.id)),
              ),

              subtitle: Text('${patient.relationship} · ${patient.timezone}'),
            ),
          );
        },
      ),
    );
  }
}
