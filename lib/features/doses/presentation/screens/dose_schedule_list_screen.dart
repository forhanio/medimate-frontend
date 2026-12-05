import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../../medicines/data/models/medicine_model.dart';
import '../../../medicines/data/services/medicine_api_service.dart';
import '../../data/models/dose_schedule_model.dart';
import '../../../reminders/presentation/widgets/upcoming_doses_card.dart';
import '../../data/services/dose_schedule_api_service.dart';

class DoseScheduleListScreen extends StatefulWidget {
  const DoseScheduleListScreen({
    super.key,
    required this.patientId,
    required this.medicineId,
    this.apiService,
  });
  final String patientId;
  final String medicineId;
  final DoseScheduleApiService? apiService;

  @override
  State<DoseScheduleListScreen> createState() => _DoseScheduleListScreenState();
}

class _DoseScheduleListScreenState extends State<DoseScheduleListScreen> {
  late final DoseScheduleApiService _service =
      widget.apiService ??
      DoseScheduleApiService(ApiClient(authService: FirebaseAuthService()));
  late final MedicineApiService _medicineService = MedicineApiService(
    ApiClient(authService: FirebaseAuthService()),
  );
  MedicineModel? _medicine; // inactive_medicine_guard_patch2
  List<DoseScheduleModel> _schedules = const [];
  bool _loading = true;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DoseScheduleListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.medicineId != widget.medicineId) _load();
  }

  String _errorText(Object error) {
    if (error is DioException) {
      switch (error.response?.statusCode) {
        case 401:
          return 'Sign in again to continue.';
        case 403:
          return 'Verify your email first.';
        case 404:
          return 'Medicine unavailable or access denied.';
        case 409:
          return 'Synchronize your account on Home first.';
        case 422:
          return 'Please review your schedule details.';
        case 503:
          return 'Dose service temporarily unavailable.';
      }
    }
    return 'Unable to load dose schedules. Please retry.';
  }

  Future<void> _load() async {
    if (!mounted) return;
    final medicineId = widget.medicineId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final medicine = await _medicineService.getMedicine(medicineId);
      final records = await _service.list(medicineId);
      if (!mounted || widget.medicineId != medicineId) return;
      setState(() {
        _medicine = medicine;
        _schedules = records;
      });
    } catch (error) {
      if (!mounted || widget.medicineId != medicineId) return;
      setState(() => _error = _errorText(error));
    } finally {
      if (mounted && widget.medicineId == medicineId) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _openForm([String? id]) async {
    final route = id == null
        ? AppRoutes.newDoseSchedule(widget.patientId, widget.medicineId)
        : AppRoutes.editDoseSchedule(widget.patientId, widget.medicineId, id);
    final saved = await context.push<bool>(route);
    if (saved == true && mounted) await _load();
  }

  Future<void> _deactivate(DoseScheduleModel schedule) async {
    if (_busyId != null) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Deactivate schedule?'),
        content: const Text('Existing dose history remains available.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busyId = schedule.id);
    try {
      await _service.deactivate(schedule.id);
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_errorText(error))));
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Dose schedules'),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh schedules',
          onPressed: _loading ? null : _load,
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: !_loading && _error == null && _medicine?.isActive == true
          ? () => _openForm()
          : null,
      icon: const Icon(Icons.add),
      label: const Text('Add schedule'),
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!),
                const SizedBox(height: 12),
                FilledButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          )
        : _schedules.isEmpty
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                _medicine?.isActive == false
                    ? 'This medicine is inactive. New schedules are disabled; existing history is preserved.'
                    : 'No dose schedules yet. Add one to begin.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              itemCount: _schedules.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return UpcomingDosesCard(
                    schedules: _schedules,
                    onOpenHistory: (schedule) => context.push(
                      AppRoutes.doseHistory(
                        widget.patientId,
                        widget.medicineId,
                        schedule.id,
                      ),
                    ),
                  );
                }
                final s = _schedules[index - 1];
                return Card(
                  child: ListTile(
                    title: Text(
                      '${s.doseAmount} ${s.doseUnit} · ${s.timeHHmm}',
                    ),
                    subtitle: Text(
                      '${s.frequencyType} · ${s.timezone} · '
                      '${s.isActive ? 'Active' : 'Inactive'}',
                    ),
                    onTap: () => context.push(
                      AppRoutes.doseHistory(
                        widget.patientId,
                        widget.medicineId,
                        s.id,
                      ),
                    ),
                    trailing: PopupMenuButton<String>(
                      enabled: _busyId == null,
                      onSelected: (value) {
                        if (value == 'edit') _openForm(s.id);
                        if (value == 'deactivate') _deactivate(s);
                        if (value == 'history') {
                          context.push(
                            AppRoutes.doseHistory(
                              widget.patientId,
                              widget.medicineId,
                              s.id,
                            ),
                          );
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'history',
                          child: Text('Dose history'),
                        ),
                        if (s.isActive) ...[
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit'),
                          ),
                          const PopupMenuItem(
                            value: 'deactivate',
                            child: Text('Deactivate'),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
  );
}
