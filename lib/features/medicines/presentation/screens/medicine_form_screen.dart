import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/models/medicine_model.dart';
import '../../data/services/medicine_api_service.dart';

class MedicineFormScreen extends StatefulWidget {
  const MedicineFormScreen({
    super.key,
    required this.patientId,
    this.medicineId,
    this.apiService,
  });

  final String patientId;
  final String? medicineId;
  final MedicineApiService? apiService;

  bool get isEditing => medicineId != null;

  @override
  State<MedicineFormScreen> createState() => _MedicineFormScreenState();
}

class _MedicineFormScreenState extends State<MedicineFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _strengthController = TextEditingController();
  final _dosageFormController = TextEditingController();
  final _stockController = TextEditingController(text: '0');
  final _refillThresholdController = TextEditingController();
  final _unitController = TextEditingController();
  final _instructionsController = TextEditingController();

  late final MedicineApiService _apiService =
      widget.apiService ??
      MedicineApiService(ApiClient(authService: FirebaseAuthService()));

  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  bool _hasLoadError = false;

  @override
  void initState() {
    super.initState();

    if (widget.isEditing) {
      _loadMedicine();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _strengthController.dispose();
    _dosageFormController.dispose();
    _stockController.dispose();
    _refillThresholdController.dispose();
    _unitController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  String _describeError(Object error) {
    if (error is DioException) {
      switch (error.response?.statusCode) {
        case 400:
        case 422:
          return 'Please check the medicine information.';
        case 401:
          return 'Session expired. Please sign in again.';
        case 403:
          return 'Email verification is required.';
        case 404:
          return 'Medicine or patient not found.';
        case 409:
          return 'Account synchronization is required.';
        case 503:
          return 'Medicine service unavailable. Please retry.';
      }
    }

    return 'Request failed. Please try again.';
  }

  Future<void> _loadMedicine() async {
    final medicineId = widget.medicineId;

    if (medicineId == null) return;

    setState(() {
      _isLoading = true;
      _hasLoadError = false;
      _errorMessage = null;
    });

    try {
      final medicine = await _apiService.getMedicine(medicineId);

      if (!mounted) return;

      if (medicine.patientProfileId != widget.patientId) {
        setState(() {
          _hasLoadError = true;
          _errorMessage = 'Medicine does not belong to this patient.';
        });
        return;
      }

      _nameController.text = medicine.name;
      _strengthController.text = medicine.strength ?? '';
      _dosageFormController.text = medicine.dosageForm ?? '';
      _stockController.text = medicine.stockQuantity;
      _refillThresholdController.text = medicine.refillThreshold ?? '';
      _unitController.text = medicine.stockUnit;
      _instructionsController.text = medicine.instructions ?? '';
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _hasLoadError = true;
        _errorMessage = _describeError(error);
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String? _validateName(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) return 'Medicine name is required.';
    if (text.length > 200) return 'Maximum 200 characters.';

    return null;
  }

  String? _validateStock(String? value) {
    final text = value?.trim() ?? '';

    // PostgreSQL NUMERIC(12,3): at most nine integer
    // digits and three fractional digits.
    final pattern = RegExp(r'^\d{1,9}(\.\d{1,3})?$');

    if (!pattern.hasMatch(text)) {
      return 'Use 0–999999999.999 (up to 3 decimals).';
    }

    return null;
  }

  String? _validateUnit(String? value) {
    final text = value?.trim() ?? '';

    if (text.isEmpty) return 'Stock unit is required.';
    if (text.length > 30) return 'Maximum 30 characters.';

    return null;
  }

  String? _validateRefillThreshold(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    return _validateStock(text);
  }

  String? _validateOptional(String? value, int limit) {
    if ((value?.trim().length ?? 0) > limit) {
      return 'Maximum $limit characters.';
    }

    return null;
  }

  String? _optionalText(String value) {
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  num? _optionalNumber(String value) {
    final text = value.trim();
    return text.isEmpty ? null : num.parse(text);
  }

  Future<void> _saveMedicine() async {
    if (_isLoading || _isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final input = MedicineInput(
        patientProfileId: widget.patientId,
        name: _nameController.text.trim(),
        strength: _optionalText(_strengthController.text),
        dosageForm: _optionalText(_dosageFormController.text),
        stockQuantity: num.parse(_stockController.text.trim()),
        refillThreshold: _optionalNumber(_refillThresholdController.text),
        stockUnit: _unitController.text.trim(),
        instructions: _optionalText(_instructionsController.text),
      );

      if (widget.medicineId != null) {
        await _apiService.updateMedicine(widget.medicineId!, input);
      } else {
        await _apiService.createMedicine(input);
      }

      if (!mounted) return;

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = _describeError(error);
      });
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Medicine Name *',
              border: OutlineInputBorder(),
            ),
            maxLength: 200,
            textCapitalization: TextCapitalization.words,
            validator: _validateName,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _strengthController,
            decoration: const InputDecoration(
              labelText: 'Strength',
              hintText: 'e.g. 100 mg',
              border: OutlineInputBorder(),
            ),
            maxLength: 100,
            validator: (value) => _validateOptional(value, 100),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _dosageFormController,
            decoration: const InputDecoration(
              labelText: 'Dosage Form',
              hintText: 'e.g. Tablet',
              border: OutlineInputBorder(),
            ),
            maxLength: 50,
            validator: (value) => _validateOptional(value, 50),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _stockController,
            decoration: const InputDecoration(
              labelText: 'Stock Quantity *',
              hintText: '0',
              border: OutlineInputBorder(),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: _validateStock,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _refillThresholdController,
            decoration: const InputDecoration(
              labelText: 'Refill Alert Threshold (optional)',
              hintText: 'Alert when stock reaches this amount',
              border: OutlineInputBorder(),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: _validateRefillThreshold,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _unitController,
            decoration: const InputDecoration(
              labelText: 'Stock Unit *',
              hintText: 'e.g. tablets',
              border: OutlineInputBorder(),
            ),
            maxLength: 30,
            validator: _validateUnit,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _instructionsController,
            decoration: const InputDecoration(
              labelText: 'Instructions',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
            minLines: 3,
            maxLines: 5,
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _isSaving ? null : _saveMedicine,
            icon: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(
              _isSaving
                  ? 'Saving...'
                  : widget.isEditing
                  ? 'Save Changes'
                  : 'Add Medicine',
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Medicine' : 'Add Medicine'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : widget.isEditing && _hasLoadError
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_errorMessage!),
                  ),
                  OutlinedButton(
                    onPressed: _loadMedicine,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : _buildForm(),
    );
  }
}
