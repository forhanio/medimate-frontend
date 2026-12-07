import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../../patients/data/models/patient_model.dart';
import '../../../patients/data/services/patient_api_service.dart';
import '../../data/models/prescription_model.dart';
import '../../data/services/prescription_api_service.dart';
import 'prescription_details_screen.dart';

class PrescriptionListScreen extends StatefulWidget {
  const PrescriptionListScreen({
    super.key,
    this.initialPatientId,
    this.patientApiService,
    this.prescriptionApiService,
    this.pickFile,
  });

  final String? initialPatientId;
  final PatientApiService? patientApiService;
  final PrescriptionApiService? prescriptionApiService;
  final Future<PlatformFile?> Function()? pickFile;

  @override
  State<PrescriptionListScreen> createState() => _PrescriptionListScreenState();
}

class _PrescriptionListScreenState extends State<PrescriptionListScreen> {
  late final ApiClient? _defaultClient =
      widget.patientApiService != null && widget.prescriptionApiService != null
      ? null
      : ApiClient(authService: FirebaseAuthService());

  late final PatientApiService _patientService =
      widget.patientApiService ?? PatientApiService(_defaultClient!);

  late final PrescriptionApiService _prescriptionService =
      widget.prescriptionApiService ?? PrescriptionApiService(_defaultClient!);

  List<PatientModel> _patients = const [];
  List<PrescriptionModel> _prescriptions = const [];

  String? _selectedPatientId;
  String? _patientError;
  String? _prescriptionError;

  bool _loadingPatients = true;
  bool _loadingPrescriptions = false;
  bool _uploading = false;

  int _requestGeneration = 0;

  @override
  void initState() {
    super.initState();
    _loadPatients();
  }

  @override
  void dispose() {
    _requestGeneration++;
    super.dispose();
  }

  String _describeError(Object error, {required bool patients}) {
    if (error is DioException) {
      switch (error.response?.statusCode) {
        case 400:
          return 'Invalid request. Please retry.';
        case 401:
          return 'Session expired. Please sign in again.';
        case 403:
          return 'Email verification is required.';
        case 404:
          return 'Patient not found or access denied.';
        case 409:
          return 'Synchronize your account on the Home screen first.';
        case 503:
          return 'Service unavailable. Please retry.';
      }
    }

    return patients
        ? 'Unable to load patients. Please retry.'
        : 'Unable to load prescriptions. Please retry.';
  }

  Future<void> _loadPatients() async {
    final request = ++_requestGeneration;

    setState(() {
      _loadingPatients = true;
      _patientError = null;
      _prescriptionError = null;
      _prescriptions = const [];
      _loadingPrescriptions = false;
    });

    try {
      final patients = await _patientService.getPatients();

      if (!mounted || request != _requestGeneration) return;

      final preferredId = _selectedPatientId ?? widget.initialPatientId;
      final availableIds = patients.map((patient) => patient.id).toSet();

      final selectedId =
          preferredId != null && availableIds.contains(preferredId)
          ? preferredId
          : patients.isEmpty
          ? null
          : patients.first.id;

      setState(() {
        _patients = patients;
        _selectedPatientId = selectedId;
        _loadingPatients = false;
      });

      if (selectedId != null) {
        await _loadPrescriptions(selectedId);
      }
    } catch (error) {
      if (!mounted || request != _requestGeneration) return;

      setState(() {
        _loadingPatients = false;
        _patientError = _describeError(error, patients: true);
      });
    }
  }

  Future<void> _loadPrescriptions(String patientId) async {
    final request = ++_requestGeneration;

    setState(() {
      _loadingPrescriptions = true;
      _prescriptionError = null;
      _prescriptions = const [];
    });

    try {
      final prescriptions = await _prescriptionService.getPrescriptions(
        patientId: patientId,
      );

      if (!mounted ||
          request != _requestGeneration ||
          _selectedPatientId != patientId) {
        return;
      }

      setState(() => _prescriptions = prescriptions);
    } catch (error) {
      if (!mounted ||
          request != _requestGeneration ||
          _selectedPatientId != patientId) {
        return;
      }

      setState(() {
        _prescriptionError = _describeError(error, patients: false);
      });
    } finally {
      if (mounted &&
          request == _requestGeneration &&
          _selectedPatientId == patientId) {
        setState(() => _loadingPrescriptions = false);
      }
    }
  }

  void _selectPatient(String? patientId) {
    if (patientId == null || patientId == _selectedPatientId) return;

    setState(() => _selectedPatientId = patientId);
    _loadPrescriptions(patientId);
  }

  Future<void> _refresh() async {
    if (_loadingPatients || _uploading) return;

    if (_patientError != null || _patients.isEmpty) {
      await _loadPatients();
      return;
    }
    final patientId = _selectedPatientId;
    if (patientId != null) {
      await _loadPrescriptions(patientId);
    }
  }

  static Future<PlatformFile?> _pickPrescriptionFile() {
    return FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
    );
  }

  static Future<Uint8List> _readPrescriptionBytes(PlatformFile file) async {
    final size = await file.length();
    if (size == null ||
        size <= 0 ||
        size > PrescriptionApiService.maxDocumentBytes) {
      throw const FormatException(
        'Prescription files must be between 1 byte and 10 MiB.',
      );
    }

    final buffer = BytesBuilder(copy: false);
    var total = 0;
    await for (final chunk in file.readAsByteStream()) {
      if (chunk.length > PrescriptionApiService.maxDocumentBytes - total) {
        throw const FormatException(
          'Prescription files must be 10 MiB or smaller.',
        );
      }
      total += chunk.length;
      buffer.add(chunk);
    }
    if (total != size) {
      throw const FormatException('Could not read the selected file.');
    }
    return buffer.takeBytes();
  }

  String _uploadError(Object error) {
    if (error is FormatException) return error.message.toString();
    if (error is DioException) {
      return switch (error.response?.statusCode) {
        400 || 415 => 'Choose a valid PDF, JPEG, or PNG prescription.',
        401 => 'Session expired. Please sign in again.',
        403 => 'Email verification is required.',
        404 => 'Prescription upload is disabled until private storage is configured.',
        409 => 'Synchronize your account before uploading.',
        413 => 'Prescription files must be 10 MiB or smaller.',
        422 => 'The prescription file could not be validated.',
        503 => 'Prescription storage is unavailable. Please retry.',
        _ => 'Unable to upload prescription. Please retry.',
      };
    }
    return 'Unable to upload prescription. Please retry.';
  }

  Future<void> _pickAndUpload() async {
    final patientId = _selectedPatientId;
    if (patientId == null || _uploading || _loadingPrescriptions) return;

    try {
      final file = await (widget.pickFile ?? _pickPrescriptionFile)();
      if (!mounted || file == null) return;
      final bytes = await _readPrescriptionBytes(file);
      if (!mounted) return;

      setState(() => _uploading = true);
      final uploaded = await _prescriptionService.uploadPrescription(
        patientId: patientId,
        fileName: file.name,
        bytes: bytes,
      );
      if (!mounted) return;
      await _loadPrescriptions(patientId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${uploaded.originalFilename} uploaded.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_uploadError(error))));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  String _formatDate(DateTime value) {
    final local = value.toLocal();
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes bytes';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Prescriptions'),
        actions: [
          IconButton(
            tooltip: 'Refresh Prescriptions',
            onPressed: _loadingPatients || _loadingPrescriptions || _uploading
                ? null
                : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _buildBody(),
      floatingActionButton: _selectedPatientId == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _uploading || _loadingPatients || _loadingPrescriptions
                  ? null
                  : _pickAndUpload,
              icon: _uploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.upload_file_outlined),
              label: Text(_uploading ? 'Uploading...' : 'Upload prescription'),
            ),
    );
  }

  Widget _buildBody() {
    if (_loadingPatients) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_patientError != null) {
      return _messageState(
        icon: Icons.error_outline,
        title: 'Unable to load patients',
        description: _patientError!,
        onRetry: _loadPatients,
      );
    }

    if (_patients.isEmpty) {
      return _messageState(
        icon: Icons.person_outline,
        title: 'No patients yet',
        description: 'Add a patient to view prescriptions.',
        onRetry: _loadPatients,
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: DropdownButtonFormField<String>(
            key: ValueKey(_selectedPatientId),
            initialValue: _selectedPatientId,
            decoration: const InputDecoration(
              labelText: 'Select patient',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.person_outline),
            ),
            isExpanded: true,
            items: _patients
                .map(
                  (patient) => DropdownMenuItem<String>(
                    value: patient.id,
                    child: Text(
                      patient.displayName,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: _uploading ? null : _selectPatient,
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: _buildPrescriptionContent(),
          ),
        ),
      ],
    );
  }

  Widget _buildPrescriptionContent() {
    if (_loadingPrescriptions) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_prescriptionError != null) {
      return _scrollableMessage(
        icon: Icons.error_outline,
        title: 'Unable to load prescriptions',
        description: _prescriptionError!,
      );
    }

    if (_prescriptions.isEmpty) {
      return _scrollableMessage(
        icon: Icons.description_outlined,
        title: 'No prescriptions yet',
        description: 'Prescriptions for this patient will appear here.',
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: _prescriptions.length,
      separatorBuilder: (_, _) => const Divider(),
      itemBuilder: (context, index) {
        final prescription = _prescriptions[index];
        final date = prescription.prescriptionDate ?? prescription.createdAt;

        return ListTile(
          key: ValueKey('prescription-${prescription.id}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            final deleted = await Navigator.of(context).push<bool>(
              MaterialPageRoute<bool>(
                builder: (_) => PrescriptionDetailsScreen(
                  prescriptionId: prescription.id,
                  prescriptionApiService: _prescriptionService,
                ),
              ),
            );
            if (mounted && deleted == true) await _refresh();
          },
          leading: const Icon(Icons.description_outlined),
          title: Text(
            prescription.originalFilename,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            '${prescription.mimeType} · '
            '${_formatSize(prescription.fileSizeBytes)}\n'
            'Date: ${_formatDate(date)}',
          ),
          isThreeLine: true,
        );
      },
    );
  }

  Widget _scrollableMessage({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 80),
        _messageContent(
          icon: icon,
          title: title,
          description: description,
          onRetry: _refresh,
        ),
      ],
    );
  }

  Widget _messageState({
    required IconData icon,
    required String title,
    required String description,
    required VoidCallback onRetry,
  }) {
    return Center(
      child: _messageContent(
        icon: icon,
        title: title,
        description: description,
        onRetry: onRetry,
      ),
    );
  }

  Widget _messageContent({
    required IconData icon,
    required String title,
    required String description,
    required VoidCallback onRetry,
  }) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 56),
          const SizedBox(height: 16),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(description, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
