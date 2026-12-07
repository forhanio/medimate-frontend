import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/models/prescription_model.dart';
import '../../data/services/prescription_api_service.dart';
import '../../data/services/prescription_document_save_service.dart';
import '../../data/services/prescription_document_share_service.dart';
import 'prescription_document_viewer_screen.dart';

class PrescriptionDetailsScreen extends StatefulWidget {
  const PrescriptionDetailsScreen({
    super.key,
    required this.prescriptionId,
    this.prescriptionApiService,
    this.documentSaveService,
    this.documentShareService,
  });

  final String prescriptionId;
  final PrescriptionApiService? prescriptionApiService;
  final PrescriptionDocumentSaveService? documentSaveService;
  final PrescriptionDocumentShareService? documentShareService;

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

  late final PrescriptionDocumentShareService _shareService =
      widget.documentShareService ?? PrescriptionDocumentShareService();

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
  bool _shareLoading = false;
  String? _shareMessage;
  int _shareGeneration = 0;
  bool _deleting = false;
  String? _deleteError;

  bool get _actionInProgress =>
      _documentLoading || _saveLoading || _shareLoading || _deleting;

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
      _shareGeneration++;
      _shareLoading = false;
      _shareMessage = null;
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
    _shareGeneration++;
    super.dispose();
  }

  Future<void> _loadPrescription() async {
    final request = ++_requestGeneration;
    _documentGeneration++;
    _saveGeneration++;
    _shareGeneration++;
    _shareLoading = false;
    _shareMessage = null;

    _documentLoading = false;
    _documentError = null;
    _saveLoading = false;
    _saveMessage = null;
    _saveSuccess = false;

    setState(() {
      _loading = true;
      _error = null;
      _prescription = null;
      _deleting = false;
      _deleteError = null;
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

    if (prescription == null || _loading || _actionInProgress) {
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

    if (prescription == null || _loading || _actionInProgress) {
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

  Future<void> _shareDocument() async {
    final prescription = _prescription;

    if (prescription == null || _loading || _actionInProgress) {
      return;
    }

    final request = ++_shareGeneration;

    setState(() {
      _shareLoading = true;
      _shareMessage = null;
    });

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Share prescription?'),
          content: const Text(
            'This document may contain sensitive medical information. '
            'The app you choose can receive and retain a copy. '
            'Only continue if you trust the recipient.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Continue to Share'),
            ),
          ],
        ),
      );

      if (!mounted ||
          request != _shareGeneration ||
          widget.prescriptionId != prescription.id) {
        return;
      }

      if (confirmed != true) {
        setState(() {
          _shareLoading = false;
        });
        return;
      }

      // No document is downloaded before explicit consent.
      final bytes = await _service.getPrescriptionFile(prescription);

      if (!mounted ||
          request != _shareGeneration ||
          widget.prescriptionId != prescription.id) {
        return;
      }

      // Revalidate document and open the native share sheet.
      final outcome = await _shareService.shareDocument(prescription, bytes);

      if (!mounted ||
          request != _shareGeneration ||
          widget.prescriptionId != prescription.id) {
        return;
      }

      setState(() {
        _shareLoading = false;
        _shareMessage = switch (outcome) {
          PrescriptionShareOutcome.completed =>
            'Share sheet reported completion.',
          PrescriptionShareOutcome.dismissed => 'Sharing was cancelled.',
          PrescriptionShareOutcome.unconfirmed =>
            'Share sheet opened. Delivery status is not tracked.',
        };
      });
    } catch (error) {
      if (!mounted ||
          request != _shareGeneration ||
          widget.prescriptionId != prescription.id) {
        return;
      }

      setState(() {
        _shareLoading = false;
        _shareMessage = error is FormatException
            ? 'Document validation failed. Please retry.'
            : error is DioException
            ? _describeError(error)
            : 'Unable to share document. Please retry.';
      });
    }
  }

  Future<void> _deletePrescription() async {
    final prescription = _prescription;
    if (prescription == null || _loading || _actionInProgress) return;
    final generation = _requestGeneration;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete prescription?'),
        content: const Text(
          'The prescription and its stored document will be removed.',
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
    if (!mounted || generation != _requestGeneration || confirmed != true) {
      return;
    }

    setState(() {
      _deleting = true;
      _deleteError = null;
    });
    try {
      await _service.deletePrescription(prescription.id);
      if (!mounted || generation != _requestGeneration) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted || generation != _requestGeneration) return;
      setState(() {
        _deleting = false;
        _deleteError =
            error is DioException && error.response?.statusCode == 401
            ? 'Session expired. Please sign in again.'
            : 'Unable to delete this prescription. Refresh the list and try again.';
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
    return PopScope(
      canPop: !_deleting,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Prescription Details'),
          actions: [
            IconButton(
              tooltip: 'Refresh Details',
              onPressed: _loading || _deleting ? null : _loadPrescription,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: _buildBody(),
      ),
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
          onPressed: _actionInProgress ? null : _openDocument,
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('View Document'),
        ),

        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const ValueKey('save-prescription-document'),
          onPressed: _actionInProgress ? null : _saveDocument,
          icon: const Icon(Icons.download_outlined),
          label: const Text('Save Document'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const ValueKey('share-prescription-document'),
          onPressed: _actionInProgress ? null : _shareDocument,
          icon: const Icon(Icons.share_outlined),
          label: const Text('Share Document'),
        ),
        if (_shareLoading) ...[
          const SizedBox(height: 12),
          const Center(
            child: CircularProgressIndicator(
              key: ValueKey('prescription-share-loading'),
            ),
          ),
        ],
        if (_shareMessage != null) ...[
          const SizedBox(height: 12),
          Text(
            _shareMessage!,
            key: const ValueKey('prescription-share-message'),
            textAlign: TextAlign.center,
          ),
        ],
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
            onPressed: _actionInProgress ? null : _openDocument,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry Document'),
          ),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _actionInProgress ? null : _deletePrescription,
          style: OutlinedButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          icon: const Icon(Icons.delete_outline),
          label: Text(_deleting ? 'Deleting…' : 'Delete Prescription'),
        ),
        if (_deleteError case final message?) ...[
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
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
