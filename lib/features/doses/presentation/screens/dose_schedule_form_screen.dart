import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../../medicines/data/models/medicine_model.dart';
import '../../../medicines/data/services/medicine_api_service.dart';
import '../../data/models/dose_schedule_model.dart';
import '../../data/services/dose_schedule_api_service.dart';

class DoseScheduleFormScreen extends StatefulWidget {
  const DoseScheduleFormScreen({
    super.key,
    required this.medicineId,
    this.scheduleId,
    this.apiService,
    this.medicineService,
  });

  final String medicineId;
  final String? scheduleId;
  final DoseScheduleApiService? apiService;
  final MedicineApiService? medicineService;

  @override
  State<DoseScheduleFormScreen> createState() => _DoseScheduleFormScreenState();
}

class _DoseScheduleFormScreenState extends State<DoseScheduleFormScreen> {
  late final DoseScheduleApiService _service =
      widget.apiService ??
      DoseScheduleApiService(ApiClient(authService: FirebaseAuthService()));
  late final MedicineApiService _medicineService =
      widget.medicineService ??
      MedicineApiService(ApiClient(authService: FirebaseAuthService()));

  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController(text: '1');
  final _unit = TextEditingController(text: 'tablet');
  final _timezone = TextEditingController(text: 'Asia/Dhaka');
  String _frequency = 'DAILY';
  Set<int> _weekdays = {1};
  TimeOfDay _time = const TimeOfDay(hour: 8, minute: 0);
  DateTime _start = DateTime.now();
  DateTime? _end;
  MedicineModel? _medicine;
  bool _loading = true;
  bool _saving = false;
  String? _loadError;
  String? _error;

  bool get _canSave =>
      !_loading &&
      !_saving &&
      _loadError == null &&
      _medicine != null &&
      _medicine!.isActive;

  @override
  void initState() {
    super.initState();
    _amount.addListener(_refreshSummary);
    _unit.addListener(_refreshSummary);
    _load();
  }

  void _refreshSummary() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _amount.dispose();
    _unit.dispose();
    _timezone.dispose();
    super.dispose();
  }

  String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
      _error = null;
      _medicine = null;
    });
    try {
      final medicine = await _medicineService.getMedicine(widget.medicineId);
      DoseScheduleModel? schedule;
      if (widget.scheduleId != null) {
        schedule = await _service.getById(widget.scheduleId!);
        if (schedule.medicineId != widget.medicineId) {
          throw const FormatException('Schedule does not match medicine');
        }
      }
      if (!mounted) return;
      setState(() {
        _medicine = medicine;
        if (schedule != null) {
          _amount.text = schedule.doseAmount.toString();
          _unit.text = schedule.doseUnit;
          _timezone.text = schedule.timezone;
          final parts = schedule.timeHHmm.split(':');
          _time = TimeOfDay(
            hour: int.parse(parts[0]),
            minute: int.parse(parts[1]),
          );
          _frequency = schedule.frequencyType;
          _weekdays = {...?schedule.daysOfWeek};
          _start = DateTime.parse(schedule.startDate);
          _end = schedule.endDate == null
              ? null
              : DateTime.parse(schedule.endDate!);
        }
      });
    } catch (error) {
      if (mounted) {
        setState(() => _loadError = _errorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate({required bool end}) async {
    final initial = end ? (_end ?? _start) : _start;
    final selected = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (!mounted || selected == null) return;
    setState(() {
      if (end) {
        _end = selected;
      } else {
        _start = selected;
      }
    });
  }

  String _errorMessage(Object error) {
    if (error is DioException) {
      switch (error.response?.statusCode) {
        case 401:
          return 'Session expired. Please sign in again.';
        case 403:
          return 'Please verify your email first.';
        case 404:
          return 'Medicine or schedule unavailable. Check its status and try again.';
        case 409:
          return 'Sync your account first or resolve the conflict.';
        case 422:
          return 'Invalid schedule. Check date, timezone and frequency.';
        case 503:
          return 'Dose scheduling temporarily unavailable.';
      }
    }
    return 'Unable to load or save schedule. Please retry.';
  }

  Future<void> _save() async {
    if (!_canSave || !_formKey.currentState!.validate()) return;
    final dose = double.tryParse(_amount.text.trim());
    if (dose == null ||
        !dose.isFinite ||
        dose <= 0 ||
        dose > 999999999.999 ||
        (dose * 1000 - (dose * 1000).round()).abs() > 0.000001) {
      setState(() => _error = 'Use a positive dose with up to 3 decimals.');
      return;
    }
    if (_frequency == 'WEEKLY' && _weekdays.isEmpty) {
      setState(() => _error = 'Select at least one weekday.');
      return;
    }
    if (_end != null && _end!.isBefore(_start)) {
      setState(() => _error = 'End date cannot precede start date.');
      return;
    }
    final input = DoseScheduleInput(
      medicineId: widget.medicineId,
      doseAmount: dose,
      doseUnit: _unit.text,
      scheduledTime:
          '${_time.hour.toString().padLeft(2, '0')}:'
          '${_time.minute.toString().padLeft(2, '0')}',
      timezone: _timezone.text,
      frequencyType: _frequency,
      daysOfWeek: _frequency == 'WEEKLY' ? (_weekdays.toList()..sort()) : null,
      startDate: _date(_start),
      endDate: _end == null ? null : _date(_end!),
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // Recheck server state immediately before saving: UI state can become stale.
      final latestMedicine = await _medicineService.getMedicine(
        widget.medicineId,
      );
      if (!mounted) return;
      setState(() => _medicine = latestMedicine);
      if (!latestMedicine.isActive) {
        setState(
          () => _error =
              'This medicine is inactive. New schedules are not allowed.',
        );
        return;
      }
      if (widget.scheduleId == null) {
        await _service.create(input);
      } else {
        await _service.update(widget.scheduleId!, input);
      }
      if (mounted) context.pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _sectionTitle(BuildContext context, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 12, top: 6),
    child: Text(label, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _dateTile(
    String label,
    String value,
    VoidCallback action, {
    VoidCallback? onClear,
  }) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: const Icon(Icons.calendar_month_outlined),
      title: Text(label),
      subtitle: Text(value),
      onTap: action,
      trailing: onClear == null
          ? const Icon(Icons.chevron_right)
          : IconButton(
              tooltip: 'Remove end date',
              onPressed: onClear,
              icon: const Icon(Icons.close),
            ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.scheduleId == null
              ? 'New dose schedule'
              : 'Edit dose schedule',
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 44),
                    const SizedBox(height: 12),
                    Text(_loadError!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              ),
            )
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  Card(
                    color: colors.surfaceContainerLow,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.medication_outlined,
                            color: colors.primary,
                            size: 30,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('SELECTED MEDICINE'),
                                const SizedBox(height: 4),
                                Text(
                                  _medicine?.name ?? 'Unknown medicine',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                if (_medicine?.strength?.isNotEmpty == true)
                                  Text(_medicine!.strength!),
                              ],
                            ),
                          ),
                          Chip(
                            label: Text(
                              _medicine!.isActive ? 'Active' : 'Inactive',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!_medicine!.isActive) ...[
                    const SizedBox(height: 8),
                    Card(
                      color: colors.errorContainer,
                      child: const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'This medicine is inactive. New dose schedules and edits are unavailable. Existing history remains accessible.',
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  _sectionTitle(context, 'Dose information'),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: const Key('dose_amount_field'),
                          controller: _amount,
                          enabled: _medicine!.isActive && !_saving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Dose amount',
                            hintText: 'e.g. 1',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) =>
                              double.tryParse((value ?? '').trim()) == null
                              ? 'Enter a number'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          key: const Key('dose_unit_field'),
                          controller: _unit,
                          enabled: _medicine!.isActive && !_saving,
                          decoration: const InputDecoration(
                            labelText: 'Dose unit',
                            hintText: 'tablet',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) =>
                              (value ?? '').trim().isEmpty ||
                                  value!.trim().length > 30
                              ? 'Enter a unit (max 30)'
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _sectionTitle(context, 'Frequency and time'),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'DAILY',
                        label: Text('Daily'),
                        icon: Icon(Icons.today),
                      ),
                      ButtonSegment(
                        value: 'WEEKLY',
                        label: Text('Weekly'),
                        icon: Icon(Icons.date_range),
                      ),
                    ],
                    selected: {_frequency},
                    onSelectionChanged: _medicine!.isActive && !_saving
                        ? (selection) =>
                              setState(() => _frequency = selection.first)
                        : null,
                  ),
                  if (_frequency == 'WEEKLY') ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      children: [
                        for (final (i, label) in [
                          'Mon',
                          'Tue',
                          'Wed',
                          'Thu',
                          'Fri',
                          'Sat',
                          'Sun',
                        ].indexed)
                          FilterChip(
                            label: Text(label),
                            selected: _weekdays.contains(i + 1),
                            onSelected: _medicine!.isActive && !_saving
                                ? (selected) => setState(() {
                                    if (selected) {
                                      _weekdays.add(i + 1);
                                    } else {
                                      _weekdays.remove(i + 1);
                                    }
                                  })
                                : null,
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.access_time_outlined),
                      title: const Text('Scheduled time'),
                      subtitle: Text(_time.format(context)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _medicine!.isActive && !_saving
                          ? () async {
                              final selected = await showTimePicker(
                                context: context,
                                initialTime: _time,
                              );
                              if (mounted && selected != null) {
                                setState(() => _time = selected);
                              }
                            }
                          : null,
                    ),
                  ),
                  const SizedBox(height: 22),
                  _sectionTitle(context, 'Duration and timezone'),
                  _dateTile(
                    'Start date',
                    _date(_start),
                    () => _pickDate(end: false),
                  ),
                  _dateTile(
                    'End date',
                    _end == null ? 'No end date' : _date(_end!),
                    () => _pickDate(end: true),
                    onClear: _end == null
                        ? null
                        : () => setState(() => _end = null),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _timezone,
                    enabled: _medicine!.isActive && !_saving,
                    decoration: const InputDecoration(
                      labelText: 'Timezone',
                      helperText: 'IANA timezone, e.g. Asia/Dhaka',
                      prefixIcon: Icon(Icons.public),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) =>
                        (value ?? '').trim().isEmpty ||
                            value!.trim().length > 64
                        ? 'Enter timezone (max 64)'
                        : null,
                  ),
                  const SizedBox(height: 22),
                  Card(
                    color: colors.surfaceContainerLow,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Schedule summary',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${_amount.text.trim()} ${_unit.text.trim()} • '
                            '${_frequency == 'DAILY' ? 'Every day' : '${_weekdays.length} days/week'} • '
                            '${_time.format(context)}',
                          ),
                          Text(
                            'Starts ${_date(_start)}${_end == null ? '' : ' · Ends ${_date(_end!)}'}',
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: colors.error)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    key: const Key('save_dose_schedule'),
                    onPressed: _canSave ? _save : null,
                    icon: const Icon(Icons.check),
                    label: Text(_saving ? 'Saving...' : 'Save schedule'),
                  ),
                ],
              ),
            ),
    );
  }
}
