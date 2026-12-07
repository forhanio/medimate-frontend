import 'package:flutter/material.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:medimate_app/features/home/data/todays_doses_loader.dart';
import 'package:medimate_app/features/reminders/data/android_dose_notifications.dart';

/// On-demand dashboard. No network request until the user taps Load.
class TodaysDosesPanel extends StatefulWidget {
  const TodaysDosesPanel({super.key, this.loadDoses});

  final Future<List<HomeUpcomingDose>> Function()? loadDoses;

  @override
  State<TodaysDosesPanel> createState() => _TodaysDosesPanelState();
}

class _TodaysDosesPanelState extends State<TodaysDosesPanel>
    with WidgetsBindingObserver {
  bool _loading = false;
  bool _enabling = false;
  AndroidReminderStatus? _reminderStatus;
  bool _statusChecking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshReminderStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshReminderStatus();
  }

  Future<void> _refreshReminderStatus() async {
    if (_statusChecking) return;
    setState(() => _statusChecking = true);
    try {
      final status = await const AndroidDoseNotifications().permissionStatus();
      if (!mounted) return;
      setState(() => _reminderStatus = status);
    } catch (_) {
      if (!mounted) return;
      setState(() => _reminderStatus = null);
    } finally {
      if (mounted) setState(() => _statusChecking = false);
    }
  }

  String get _reminderStatusLabel {
    if (_statusChecking) return 'Checking notification settings…';
    final status = _reminderStatus;
    if (status == null) {
      return 'Notification status unavailable. Tap Enable reminders to retry.';
    }
    if (!status.enabled) {
      return 'Phone notifications are off. Tap Enable reminders to allow them.';
    }
    final timing = status.exact
        ? 'Precise timing enabled.'
        : 'Approximate timing. Android may delay reminders.';
    if (status.scheduled == 0) {
      return '$timing No future reminders tracked yet.';
    }
    return '$timing ${status.scheduled} future reminder(s) tracked.';
  }

  bool _loaded = false;
  String? _error;
  List<HomeUpcomingDose> _doses = const [];

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final doses = await (widget.loadDoses ?? TodaysDosesLoader().load)();
      if (!mounted) return;
      setState(() {
        _doses = doses;
        _loaded = true;
      });
      await _refreshReminderStatus();
    } catch (_) {
      if (!mounted) return;
      // Do not leak API response details, patient records or credentials.
      setState(
        () => _error =
            'Could not load today’s doses. Check your connection and retry.',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _enableNotifications() async {
    if (_enabling) return;
    setState(() => _enabling = true);
    try {
      final granted = await const AndroidDoseNotifications()
          .requestPermission();
      if (!mounted) return;
      if (granted) {
        await _load();
        await _refreshReminderStatus();
        if (!mounted) return;
        if (_error == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _reminderStatus?.scheduled == 0
                    ? 'No future reminders tracked. Check active schedules.'
                    : 'Reminder sync checked. Device delivery is not guaranteed.',
              ),
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Allow notifications, then tap Enable reminders again.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to enable Android reminders.')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _enabling = false);
        await _refreshReminderStatus();
      }
    }
  }

  Future<void> _openTimingSettings() async {
    try {
      await const AndroidDoseNotifications().requestExactAlarmAccess();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open Alarms & reminders.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    tzdata.initializeTimeZones();
    return Card(
      key: const Key('home-todays-doses'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.today_outlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Today’s upcoming doses',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  key: const Key('today-doses-refresh'),
                  tooltip: _loaded
                      ? 'Refresh today’s doses'
                      : 'Load today’s doses',
                  onPressed: _loading ? null : _load,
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
            const SizedBox(height: 4),
            Text(
              _reminderStatusLabel,
              key: const Key('reminder-permission-status'),
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('enable-dose-reminders'),
              onPressed: _enabling || _loading ? null : _enableNotifications,
              icon: const Icon(Icons.notifications_active_outlined),
              label: Text(
                _enabling
                    ? 'Syncing reminders...'
                    : _reminderStatus?.enabled == true
                    ? 'Sync reminders'
                    : 'Enable reminders',
              ),
            ),
            if (_reminderStatus case AndroidReminderStatus(
              enabled: true,
              exact: false,
            ))
              TextButton(
                onPressed: _openTimingSettings,
                child: const Text('Allow precise timing'),
              ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                key: const Key('today-doses-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ] else if (!_loaded) ...[
              const SizedBox(height: 8),
              const Text('Tap refresh to load today’s upcoming doses.'),
            ] else if (_doses.isEmpty) ...[
              const SizedBox(height: 8),
              const Text('No upcoming doses left today.'),
            ] else ...[
              for (final item in _doses)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.medication_outlined),
                  title: Text(item.medicineName),
                  subtitle: Text(
                    '${item.dose.schedule.doseAmount} '
                    '${item.dose.schedule.doseUnit}',
                  ),
                  trailing: Text(
                    TimeOfDay.fromDateTime(
                      tz.TZDateTime.from(
                        item.dose.whenUtc,
                        tz.getLocation(item.dose.schedule.timezone),
                      ),
                    ).format(context),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
