import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/app_routes.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../../reminders/data/refill_alert_sync_service.dart';
import '../../data/models/medicine_model.dart';
import '../../data/services/medicine_api_service.dart';

class MedicineListScreen extends StatefulWidget {
  const MedicineListScreen({
    super.key,
    required this.patientId,
    this.apiService,
    this.refillAlertSyncService,
  });

  final String patientId;
  final MedicineApiService? apiService;
  final RefillAlertSyncService? refillAlertSyncService;

  @override
  State<MedicineListScreen> createState() => _MedicineListScreenState();
}

class _MedicineListScreenState extends State<MedicineListScreen> {
  late final MedicineApiService _apiService =
      widget.apiService ??
      MedicineApiService(ApiClient(authService: FirebaseAuthService()));
  late final RefillAlertSyncService _refillAlertSyncService =
      widget.refillAlertSyncService ?? RefillAlertSyncService();

  bool _isLoading = true;
  String? _errorMessage;
  List<MedicineModel> _medicines = const [];
  String? _deactivatingMedicineId;

  @override
  void initState() {
    super.initState();
    _loadMedicines();
  }

  @override
  void didUpdateWidget(covariant MedicineListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.patientId != widget.patientId) {
      _loadMedicines();
    }
  }

  String _describeError(Object error) {
    if (error is DioException) {
      switch (error.response?.statusCode) {
        case 400:
          return 'Invalid patient identifier.';
        case 401:
          return 'Session expired. Please sign in again.';
        case 403:
          return 'Email verification is required.';
        case 404:
          return 'Patient not found or access denied.';
        case 409:
          return 'Synchronize your account on the Home screen first.';
        case 503:
          return 'Medicine service is unavailable. Please retry.';
      }
    }

    return 'Unable to load medicines. Please retry.';
  }

  Future<void> _loadMedicines() async {
    if (!mounted) return;

    final requestedPatientId = widget.patientId;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final medicines = await _apiService.getMedicines(requestedPatientId);

      if (!mounted || widget.patientId != requestedPatientId) return;

      setState(() {
        _medicines = medicines;
      });
      try {
        await _refillAlertSyncService.synchronize(
          patientId: requestedPatientId,
          medicines: medicines,
        );
      } catch (_) {
        if (mounted && widget.patientId == requestedPatientId) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Local refill alerts could not be updated.'),
            ),
          );
        }
      }
    } catch (error) {
      if (!mounted || widget.patientId != requestedPatientId) return;

      setState(() {
        _errorMessage = _describeError(error);
      });
    } finally {
      if (mounted && widget.patientId == requestedPatientId) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _displayQuantity(String quantity) {
    final value = double.tryParse(quantity);

    if (value == null) return quantity;

    return value.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  Future<void> _openMedicineForm({String? medicineId}) async {
    final route = medicineId == null
        ? AppRoutes.newMedicine(widget.patientId)
        : AppRoutes.editMedicine(widget.patientId, medicineId);

    final saved = await context.push<bool>(route);

    if (!mounted) return;

    if (saved == true) {
      await _loadMedicines();
    }
  }

  Future<void> _deactivateMedicine(MedicineModel medicine) async {
    if (!medicine.isActive || _deactivatingMedicineId != null) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Deactivate Medicine?'),
        content: Text(
          'Deactivate "${medicine.name}"? '
          'The medicine will remain in your records.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;
    if (_deactivatingMedicineId != null) return;

    setState(() {
      _deactivatingMedicineId = medicine.id;
    });

    try {
      await _apiService.deactivateMedicine(medicine.id);

      if (!mounted) return;

      await _loadMedicines();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Medicine deactivated successfully.')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_describeError(error))));
    } finally {
      if (mounted) {
        setState(() => _deactivatingMedicineId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Medicines'),
        actions: [
          IconButton(
            tooltip: 'Refresh Medicines',
            onPressed: _isLoading ? null : _loadMedicines,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _deactivatingMedicineId != null
            ? null
            : () => _openMedicineForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add Medicine'),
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
                onPressed: _loadMedicines,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_medicines.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.medication_outlined, size: 64),
              const SizedBox(height: 16),
              Text(
                'No medicines yet',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Medicines for this patient will appear here.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _loadMedicines,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadMedicines,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _medicines.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final medicine = _medicines[index];

          final details = [
            if (medicine.strength?.isNotEmpty == true) medicine.strength!,
            if (medicine.dosageForm?.isNotEmpty == true) medicine.dosageForm!,
            '${_displayQuantity(medicine.stockQuantity)} '
                '${medicine.stockUnit}',
          ];

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        child: Icon(Icons.medication_outlined),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          medicine.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Chip(
                        label: Text(medicine.isActive ? 'Active' : 'Inactive'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(details.join(' · ')),
                  if (medicine.refillNeeded) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Refill needed: stock is at or below '
                        '${medicine.refillThreshold} ${medicine.stockUnit}.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () => context.push(
                        AppRoutes.doseSchedules(widget.patientId, medicine.id),
                      ),
                      icon: const Icon(Icons.schedule_outlined),
                      label: const Text('Dose schedules'),
                    ),
                  ),
                  if (medicine.isActive) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: _deactivatingMedicineId != null
                              ? null
                              : () =>
                                    _openMedicineForm(medicineId: medicine.id),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Edit'),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: _deactivatingMedicineId != null
                              ? null
                              : () => _deactivateMedicine(medicine),
                          icon: const Icon(Icons.block_outlined),
                          label: Text(
                            _deactivatingMedicineId == medicine.id
                                ? 'Deactivating...'
                                : 'Deactivate',
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
