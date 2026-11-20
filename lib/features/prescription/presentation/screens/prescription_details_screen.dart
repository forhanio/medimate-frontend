import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/models/prescription_model.dart';
import '../../data/services/prescription_api_service.dart';
import '../../data/services/prescription_document_save_service.dart';
import 'prescription_document_viewer_screen.dart';

class PrescriptionDetailsScreen extends StatefulWidget {
  const PrescriptionDetailsScreen({
    super.key,
    required this.prescriptionId,
    this.prescriptionApiService,
    this.documentSaveService,
  });

  final String prescriptionId;
  final PrescriptionApiService? prescriptionApiService;
  final PrescriptionDocumentSaveService? documentSaveService;

  @override
  State<PrescriptionDetailsScreen> createState() =>
      _PrescriptionDetailsScreenState();
}

class _PrescriptionDetailsScreenState extends State<PrescriptionDetailsScreen> {
  late final PrescriptionApiService _service =
      widget.prescriptionApiService ??
      PrescriptionApiService(ApiClient(authService: FirebaseAuthService()));

  late final PrescriptionDocumentSaveService _saveService =
      widget.documentSaveService ?? PrescriptionDocumentSaveService();

  PrescriptionModel? _prescription;
  String? _error;

  bool _loading = true;
  int _requestGeneration = 0;
  bool _documentLoading = false;
  String? _documentError;
  int _documentGeneration = 0;
  int _saveGeneration = 0;
  bool _saveLoading = false;
  String? _saveMessage;
  bool _saveSuccess = false;

  @override
  void initState() {
    super.initState();
    _loadPrescription();
  }

  @override
  void didUpdateWidget(covariant PrescriptionDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.prescriptionId != widget.prescriptionId) {
      _documentGeneration++;
      _saveGeneration++;
      _documentLoading = false;
      _documentError = null;
      _saveLoading = false;
      _saveMessage = null;
      _saveSuccess = false;
      _loadPrescription();
    }
  }

  @override
  void dispose() {
    _requestGeneration++;
    _documentGeneration++;
    _saveGeneration++;
    super.dispose();
  }

  Future<void> _loadPrescription() async {
    final request = ++_requestGeneration;
    _documentGeneration++;
    _saveGeneration++;

    _documentLoading = false;
    _documentError = null;
    _saveLoading = false;
    _saveMessage = null;
    _saveSuccess = false;

    setState(() {
      _loading = true;
      _error = null;
      _prescription = null;
    });

    try {
      final result = await _service.getPrescription(widget.prescriptionId);

      if (!mounted || request != _requestGeneration) return;

      setState(() {
        _prescription = result;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _requestGeneration) return;

      setState(() {
        _error = _describeError(error);
        _loading = false;
      });
    }
  }

  String _describeError(Object error) {
    if (error is DioException) {
      switch (error.response?.statusCode) {
        case 400:
          return 'Invalid prescription request.';
        case 401:
          return 'Session expired. Please sign in again.';
        case 403:
          return 'You do not have access to this prescription.';
        case 404:
          return 'Prescription not found or access denied.';
        case 409:
          return 'Synchronize your account on the Home screen first.';
        case 503:
          return 'Service unavailable. Please retry.';
      }
    }

    return 'Unable to load prescription details. Please retry.';
  }

  Future<void> _openDocument() async {
    final prescription = _prescription;

    if (prescription == null || _loading || _documentLoading || _saveLoading) {
      return;
    }

    final request = ++_documentGeneration;

    setState(() {
      _documentLoading = true;
      _documentError = null;
    });

    try {
      final bytes = await _service.getPrescriptionFile(prescription);

      if (!mounted ||
          request != _documentGeneration ||
          widget.prescriptionId != prescription.id) {
        return;
      }

      setState(() {
        _documentLoading = false;
      });

      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => PrescriptionDocumentViewerScreen(
            bytes: bytes,
            mimeType: prescription.mimeType,
          ),
        ),
      );
    } catch (error) {
      if (!mounted || request != _documentGeneration) return;

      setState(() {
        _documentLoading = false;
        _documentError = error is FormatException
            ? 'Document validation failed. Please retry.'
            : _describeError(error);
      });
    }
  }

  Future<void> _saveDocument() async {
    final prescription = _prescription;

    if (prescription == null || _loading || _documentLoading || _saveLoading) {
      return;
    }

    final request = ++_saveGeneration;

    setState(() {
      _saveLoading = true;
      _saveMessage = null;
      _saveSuccess = false;
    });

    try {
      // Reuse Firebase-authenticated and bounded document fetching.
      final bytes = await _service.getPrescriptionFile(prescription);

      if (!mounted ||
          request != _saveGeneration ||
          widget.prescriptionId != prescription.id) {
        return;
      }

      // Revalidates document bytes before opening the system dialog.
      final saved = await _saveService.saveDocument(prescription, bytes);

      if (!mounted ||
          request != _saveGeneration ||
          widget.prescriptionId != prescription.id) {
        return;
      }

      setState(() {
        _saveLoading = false;
        _saveSuccess = saved;
        _saveMessage = saved
            ? 'Document saved to selected location.'
            : 'Document was not saved.';
      });
    } catch (error) {
      if (!mounted ||
          request != _saveGeneration ||
          widget.prescriptionId != prescription.id) {
        return;
      }

      setState(() {
        _saveLoading = false;
        _saveSuccess = false;
        _saveMessage = error is FormatException
            ? 'Document validation failed. Please retry.'
            : error is DioException
            ? _describeError(error)
            : 'Unable to save document. Please retry.';
      });
    }
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  String _formatDateTime(DateTime date) {
    final local = date.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');

    return '${_formatDate(date)} $hour:$minute';
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes bytes';

    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }

    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _documentType(String mimeType) {
    switch (mimeType) {
      case 'application/pdf':
        return 'PDF Document';
      case 'image/jpeg':
        return 'JPEG Image';
      case 'image/png':
        return 'PNG Image';
      default:
        return 'Document';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Prescription Details'),
        actions: [
          IconButton(
            tooltip: 'Refresh Details',
            onPressed: _loading ? null : _loadPrescription,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 56),
              const SizedBox(height: 16),
              Text(
                'Unable to load prescription',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _loadPrescription,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final prescription = _prescription;

    if (prescription == null) {
      return const Center(child: Text('No prescription details available.'));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(Icons.description_outlined, size: 64),
                const SizedBox(height: 16),
                Text(
                  prescription.originalFilename,
                  key: const ValueKey('prescription-filename'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(_documentType(prescription.mimeType)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              _detailRow('Document type', prescription.mimeType),
              const Divider(height: 1),
              _detailRow('File size', _formatSize(prescription.fileSizeBytes)),
              const Divider(height: 1),
              _detailRow(
                'Prescription date',
                prescription.prescriptionDate == null
                    ? 'Not specified'
                    : _formatDate(prescription.prescriptionDate!),
              ),
              const Divider(height: 1),
              _detailRow('Created at', _formatDateTime(prescription.createdAt)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const ValueKey('view-prescription-document'),
          onPressed: (_documentLoading || _saveLoading) ? null : _openDocument,
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('View Document'),
        ),

        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const ValueKey('save-prescription-document'),
          onPressed: (_documentLoading || _saveLoading) ? null : _saveDocument,
          icon: const Icon(Icons.download_outlined),
          label: const Text('Save Document'),
        ),
        if (_saveLoading) ...[
          const SizedBox(height: 12),
          const Center(
            child: CircularProgressIndicator(
              key: ValueKey('prescription-save-loading'),
            ),
          ),
        ],
        if (_saveMessage != null) ...[
          const SizedBox(height: 12),
          Text(
            _saveMessage!,
            key: const ValueKey('prescription-save-message'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _saveSuccess
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.error,
            ),
          ),
        ],
        if (_documentLoading) ...[
          const SizedBox(height: 16),
          const Center(
            child: CircularProgressIndicator(
              key: ValueKey('prescription-document-loading'),
            ),
          ),
        ],
        if (_documentError != null) ...[
          const SizedBox(height: 16),
          Text(
            _documentError!,
            key: const ValueKey('prescription-document-error'),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _saveLoading ? null : _openDocument,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry Document'),
          ),
        ],
      ],
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(flex: 3, child: Text(value, textAlign: TextAlign.end)),
        ],
      ),
    );
  }
}
