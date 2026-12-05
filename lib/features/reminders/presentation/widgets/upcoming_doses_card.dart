import 'package:flutter/material.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../doses/data/models/dose_schedule_model.dart';
import '../../domain/reminder_planner.dart';

/// Read-only preview for one medicine. Does not create device notifications.
class UpcomingDosesCard extends StatelessWidget {
  const UpcomingDosesCard({
    super.key,
    required this.schedules,
    required this.onOpenHistory,
    this.now,
  });

  final List<DoseScheduleModel> schedules;
  final void Function(DoseScheduleModel) onOpenHistory;
  final DateTime? now;

  String _localTime(UpcomingDose item) {
    tzdata.initializeTimeZones();
    final local = tz.TZDateTime.from(
      item.whenUtc,
      tz.getLocation(item.schedule.timezone),
    );
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final upcoming = planUpcomingDoses(
      schedules,
      now: now ?? DateTime.now(),
      maxResults: 5,
    );
    return Card(
      key: const Key('upcoming-doses-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.notifications_active_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Upcoming doses',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Schedule preview only — phone alerts not enabled yet.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            if (upcoming.isEmpty)
              const Text('No upcoming active doses in the next 7 days.'),
            for (final item in upcoming)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.access_time),
                title: Text(
                  '${item.schedule.doseAmount} '
                  '${item.schedule.doseUnit} · ${_localTime(item)}',
                ),
                subtitle: Text(item.schedule.timezone),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onOpenHistory(item.schedule),
              ),
          ],
        ),
      ),
    );
  }
}
