import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/models/patient_model.dart';
import '../../data/services/patient_api_service.dart';

class PatientFormScreen extends StatefulWidget {
  const PatientFormScreen({super.key, this.patientId, this.apiService});

  final String? patientId;
  final PatientApiService? apiService;

  @override
  State<PatientFormScreen> createState() => _PatientFormScreenState();
}

class _PatientFormScreenState extends State<PatientFormScreen> {
  static const relationships = [
    'SELF',
    'MOTHER',
    'FATHER',
    'SPOUSE',
    'CHILD',
    'OTHER',
  ];

  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _birthController = TextEditingController();
  final _timezoneController = TextEditingController(text: 'Asia/Dhaka');
  final _allergiesController = TextEditingController();
  final _conditionsController = TextEditingController();

  late final PatientApiService _apiService =
      widget.apiService ??
      PatientApiService(ApiClient(authService: FirebaseAuthService()));

  String _relationship = 'SELF';
  bool _isLoading = false;
  bool _isSaving = false;
  String? _loadError;

  bool get _isEditing => widget.patientId != null;

  @override
  void initState() {
    super.initState();

    if (_isEditing) {
      _loadPatient();
    }
  }

  Future<void> _loadPatient() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final patient = await _apiService.getPatient(widget.patientId!);

      if (!mounted) return;

      _nameController.text = patient.displayName;
      _birthController.text = patient.dateOfBirth ?? '';
      _timezoneController.text = patient.timezone;
      _allergiesController.text = patient.allergies ?? '';
      _conditionsController.text = patient.medicalConditions ?? '';

      setState(() {
        _relationship = patient.relationship;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _loadError = 'Unable to load patient profile.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String? _validateBirthDate(String? value) {
    final input = (value ?? '').trim();
    if (input.isEmpty) return null;

    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(input)) {
      return 'Use YYYY-MM-DD';
    }

    final parsed = DateTime.tryParse(input);

    if (parsed == null ||
        parsed.toIso8601String().substring(0, 10) != input ||
        parsed.isAfter(DateTime.now())) {
      return 'Enter a valid past or current date';
    }

    return null;
  }

  String? _optionalText(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  String _errorMessage(Object error) {
    if (error is DioException) {
      switch (error.response?.statusCode) {
        case 401:
          return 'Session expired. Please sign in again.';
        case 403:
          return 'Email verification is required.';
        case 409:
          return 'Profile conflict. A SELF profile may already exist.';
        case 422:
          return 'Invalid patient details. Check your entries.';
        case 503:
          return 'Patient service is unavailable. Try again.';
      }
    }

    return 'Unable to save patient profile. Try again.';
  }

  Future<void> _save() async {
    if (_isSaving || _isLoading) return;

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
    });

    final input = PatientInput(
      displayName: _nameController.text.trim(),
      relationship: _relationship,
      dateOfBirth: _optionalText(_birthController.text),
      timezone: _timezoneController.text.trim(),
      allergies: _optionalText(_allergiesController.text),
      medicalConditions: _optionalText(_conditionsController.text),
    );

    try {
      if (_isEditing) {
        await _apiService.updatePatient(widget.patientId!, input);
      } else {
        await _apiService.createPatient(input);
      }

      if (!mounted) return;

      context.pop(true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_errorMessage(error))));
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _birthController.dispose();
    _timezoneController.dispose();
    _allergiesController.dispose();
    _conditionsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit Patient' : 'Add Patient')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_loadError!),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _loadPatient,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : _buildForm(),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextFormField(
            controller: _nameController,
            enabled: !_isSaving,
            maxLength: 100,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Display Name *',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              final name = (value ?? '').trim();
              if (name.isEmpty) {
                return 'Display name is required';
              }
              if (name.length > 100) {
                return 'Maximum 100 characters';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _relationship,
            decoration: const InputDecoration(
              labelText: 'Relationship *',
              border: OutlineInputBorder(),
            ),
            items: relationships.map((value) {
              return DropdownMenuItem(value: value, child: Text(value));
            }).toList(),
            onChanged: _isSaving
                ? null
                : (value) {
                    if (value != null) {
                      setState(() => _relationship = value);
                    }
                  },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _birthController,
            enabled: !_isSaving,
            decoration: const InputDecoration(
              labelText: 'Date of Birth (optional)',
              hintText: 'YYYY-MM-DD',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.datetime,
            validator: _validateBirthDate,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _timezoneController,
            enabled: !_isSaving,
            maxLength: 64,
            decoration: const InputDecoration(
              labelText: 'Timezone *',
              hintText: 'Asia/Dhaka',
              border: OutlineInputBorder(),
            ),
            validator: (value) {
              if ((value ?? '').trim().isEmpty) {
                return 'Timezone is required';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _allergiesController,
            enabled: !_isSaving,
            maxLength: 5000,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Allergies (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _conditionsController,
            enabled: !_isSaving,
            maxLength: 5000,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Medical Conditions (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _isSaving ? null : _save,
            icon: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(_isSaving ? 'Saving...' : 'Save Patient'),
          ),
        ],
      ),
    );
  }
}
