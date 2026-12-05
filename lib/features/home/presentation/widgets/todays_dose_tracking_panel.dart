import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/doses/data/services/dose_log_api_service.dart';
import 'package:medimate_app/features/home/data/todays_dose_tracking_loader.dart';

/// Explicit user action only: never mark a dose automatically on loading.
class TodaysDoseTrackingPanel extends StatefulWidget {
  const TodaysDoseTrackingPanel({
    super.key,
    this.loadDoses,
    this.recordOutcome,
    this.now,
  });

  final Future<List<TodayTrackingDose>> Function()? loadDoses;
  final Future<void> Function(TodayTrackingDose dose, String status)?
  recordOutcome;
  final DateTime Function()? now;

  @override
  State<TodaysDoseTrackingPanel> createState() =>
      _TodaysDoseTrackingPanelState();
}

class _TodaysDoseTrackingPanelState extends State<TodaysDoseTrackingPanel> {
  bool _loading = false;
  bool _loaded = false;
  String? _error;
  String? _recordingKey;
  List<TodayTrackingDose> _items = const [];

  DateTime get _now => widget.now?.call() ?? DateTime.now();
  String _key(TodayTrackingDose dose) =>
      '${dose.scheduleId}:${dose.whenUtc.toUtc().millisecondsSinceEpoch}';

  Future<void> _load() async {
    if (_loading || _recordingKey != null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final doses =
          await (widget.loadDoses ?? TodaysDoseTrackingLoader().load)();
      if (!mounted) return;
      setState(() {
        _items = doses;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not load today’s dose history. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _record(TodayTrackingDose dose, String outcome) async {
    if (_recordingKey != null ||
        _loading ||
        dose.status != null ||
        !dose.isDue(_now)) {
      return;
    }
    // The backend makes outcomes immutable; require explicit confirmation.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          outcome == 'TAKEN' ? 'Confirm taken dose' : 'Confirm skipped dose',
        ),
        content: const Text(
          'This action will be saved to dose history and cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _recordingKey != null) return;
    final key = _key(dose);
    setState(() => _recordingKey = key);
    try {
      if (widget.recordOutcome != null) {
        await widget.recordOutcome!(dose, outcome);
      } else {
        final service = DoseLogApiService(
          ApiClient(authService: FirebaseAuthService()),
        );
        await service.record(
          scheduleId: dose.scheduleId,
          scheduledFor: dose.whenUtc,
          status: outcome,
        );
      }
      if (!mounted) return;
      setState(() {
        _items = [
          for (final item in _items)
            if (_key(item) == key) item.withStatus(outcome) else item,
        ];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dose marked ${outcome.toLowerCase()}.')),
      );
    } catch (error) {
      if (!mounted) return;
      final isConflict =
          error is DioException && error.response?.statusCode == 409;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isConflict
                ? 'This dose has already been recorded. Refresh to see its status.'
                : 'Could not record dose. Check your connection and retry.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _recordingKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('home-dose-tracking'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.fact_check_outlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Today’s dose tracking',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  key: const Key('tracking-refresh'),
                  tooltip: 'Refresh dose tracking',
                  onPressed: (_loading || _recordingKey != null) ? null : _load,
                  icon: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh),
                ),
              ],
            ),
            const Text(
              'Mark a dose only after its scheduled time.',
              style: TextStyle(fontSize: 12),
            ),
            if (_error != null)
              Text(
                _error!,
                key: const Key('tracking-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (!_loaded && _error == null)
              const Text(
                'Tap refresh to load today’s doses and recorded outcomes.',
              ),
            if (_loaded && _items.isEmpty)
              const Text('No active scheduled doses for today.'),
            for (final dose in _items) _doseRow(context, dose),
          ],
        ),
      ),
    );
  }

  Widget _doseRow(BuildContext context, TodayTrackingDose dose) {
    final due = dose.isDue(_now);
    final busy = _recordingKey == _key(dose);
    final canRecord =
        due && dose.status == null && _recordingKey == null && !_loading;
    final time = TimeOfDay.fromDateTime(dose.whenUtc.toLocal()).format(context);
    return Padding(
      key: ValueKey(_key(dose)),
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${dose.medicineName} · $time',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Text('${dose.amount} ${dose.unit}'),
          if (dose.status != null)
            Chip(
              label: Text(dose.status!),
              avatar: const Icon(Icons.check_circle_outline, size: 18),
            )
          else if (!due)
            const Text(
              'Upcoming — available after the scheduled time',
              style: TextStyle(fontSize: 12),
            )
          else
            Row(
              children: [
                FilledButton.tonal(
                  key: ValueKey('taken-${_key(dose)}'),
                  onPressed: canRecord ? () => _record(dose, 'TAKEN') : null,
                  child: Text(busy ? 'Saving...' : 'Taken'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  key: ValueKey('skipped-${_key(dose)}'),
                  onPressed: canRecord ? () => _record(dose, 'SKIPPED') : null,
                  child: const Text('Skip'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
