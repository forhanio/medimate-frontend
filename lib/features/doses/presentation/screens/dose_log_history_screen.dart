import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/models/dose_log_model.dart';
import '../../data/models/dose_schedule_model.dart';
import '../../data/services/dose_log_api_service.dart';
import '../../data/services/dose_schedule_api_service.dart';
import '../../domain/dose_occurrence.dart';

class DoseLogHistoryScreen extends StatefulWidget {
  const DoseLogHistoryScreen({
    super.key,
    required this.scheduleId,
    this.scheduleService,
    this.logService,
  });
  final String scheduleId;
  final DoseScheduleApiService? scheduleService;
  final DoseLogApiService? logService;

  @override
  State<DoseLogHistoryScreen> createState() => _DoseLogHistoryScreenState();
}

class _DoseLogHistoryScreenState extends State<DoseLogHistoryScreen> {
  late final ApiClient _client = ApiClient(authService: FirebaseAuthService());
  late final DoseScheduleApiService _schedules =
      widget.scheduleService ?? DoseScheduleApiService(_client);
  late final DoseLogApiService _logs =
      widget.logService ?? DoseLogApiService(_client);

  DoseScheduleModel? _schedule;
  List<DoseLogModel> _history = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;
  DateTime _selectedDay = DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DoseLogHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scheduleId != widget.scheduleId) _load();
  }

  String _message(Object error) {
    if (error is FormatException) return error.message;
    if (error is DioException) {
      switch (error.response?.statusCode) {
        case 400:
          return 'Invalid schedule or request.';
        case 401:
          return 'Session expired. Please sign in again.';
        case 403:
          return 'Email verification required.';
        case 404:
          return 'Dose schedule unavailable or access denied.';
        case 409:
          final data = error.response?.data;
          if (data is Map &&
              data['message'] == 'Dose occurrence already recorded') {
            return 'This occurrence has already been recorded.';
          }
          return 'Account synchronization or record conflict. Check Home.';
        case 422:
          return 'Invalid occurrence. Check schedule, date and timezone.';
        case 503:
          return 'Dose service unavailable. Please retry.';
      }
    }
    return 'Unable to process dose request.';
  }

  Future<void> _load() async {
    final id = widget.scheduleId;
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final schedule = await _schedules.getById(id);
      final history = await _logs.history(id);
      if (!mounted || widget.scheduleId != id) return;
      setState(() {
        _schedule = schedule;
        _history = history;
      });
    } catch (error) {
      if (mounted && widget.scheduleId == id) {
        setState(() => _error = _message(error));
      }
    } finally {
      if (mounted && widget.scheduleId == id) setState(() => _loading = false);
    }
  }

  Future<void> _pickDay() async {
    final result = await showDatePicker(
      context: context,
      initialDate: _selectedDay,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (result != null && mounted) setState(() => _selectedDay = result);
  }

  Future<void> _record(String outcome) async {
    final schedule = _schedule;
    if (_saving || schedule == null || !schedule.isActive) return;
    DateTime scheduledFor;
    try {
      scheduledFor = scheduledOccurrenceUtc(schedule, _selectedDay);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_message(error))));
      }
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Record $outcome?'),
        content: Text(
          'Schedule: ${schedule.timeHHmm} ${schedule.timezone}\n'
          'Date: ${_selectedDay.year}-${_selectedDay.month}-${_selectedDay.day}\n'
          'UTC occurrence: ${doseOccurrenceUtc(scheduledFor)}\n\n'
          'Recorded outcomes cannot be edited or deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await _logs.record(
        scheduleId: schedule.id,
        scheduledFor: scheduledFor,
        status: outcome,
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Dose outcome recorded.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_message(error))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Dose history'),
      actions: [
        IconButton(
          onPressed: _loading ? null : _load,
          tooltip: 'Refresh dose history',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!),
                FilledButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          )
        : Column(
            children: [
              if (_schedule != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        Text(
                          '${_schedule!.doseAmount} ${_schedule!.doseUnit} '
                          'at ${_schedule!.timeHHmm} (${_schedule!.timezone})',
                        ),
                        const SizedBox(height: 8),
                        ListTile(
                          title: const Text(
                            'Occurrence date (schedule timezone)',
                          ),
                          subtitle: Text(
                            '${_selectedDay.year}-${_selectedDay.month}-${_selectedDay.day}',
                          ),
                          trailing: const Icon(Icons.calendar_month),
                          onTap: _pickDay,
                        ),
                        if (_schedule!.isActive)
                          Wrap(
                            spacing: 8,
                            children: [
                              FilledButton(
                                onPressed: _saving
                                    ? null
                                    : () => _record('TAKEN'),
                                child: const Text('Taken'),
                              ),
                              OutlinedButton(
                                onPressed: _saving
                                    ? null
                                    : () => _record('MISSED'),
                                child: const Text('Missed'),
                              ),
                              OutlinedButton(
                                onPressed: _saving
                                    ? null
                                    : () => _record('SKIPPED'),
                                child: const Text('Skipped'),
                              ),
                            ],
                          )
                        else
                          const Text(
                            'Inactive schedule: history is read-only.',
                          ),
                      ],
                    ),
                  ),
                ),
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  'Recorded outcomes are permanent. Select the actual scheduled date.',
                ),
              ),
              Expanded(
                child: _history.isEmpty
                    ? const Center(child: Text('No recorded dose outcomes.'))
                    : ListView.builder(
                        itemCount: _history.length,
                        itemBuilder: (context, index) {
                          final log = _history[index];
                          return ListTile(
                            leading: Icon(
                              log.status == 'TAKEN'
                                  ? Icons.check_circle_outline
                                  : log.status == 'MISSED'
                                  ? Icons.cancel_outlined
                                  : Icons.remove_circle_outline,
                            ),
                            title: Text(log.status),
                            subtitle: Text(
                              log.scheduledFor.toLocal().toString(),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
  );
}
