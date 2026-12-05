import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/doses/data/models/dose_schedule_model.dart';
import 'package:medimate_app/features/reminders/presentation/widgets/upcoming_doses_card.dart';

DoseScheduleModel example({bool active = true}) => DoseScheduleModel(
  id: 's1',
  medicineId: 'm1',
  doseAmount: 1,
  doseUnit: 'tablet',
  scheduledTime: '08:00:00',
  timezone: 'Asia/Dhaka',
  frequencyType: 'DAILY',
  daysOfWeek: null,
  startDate: '2026-01-01',
  endDate: null,
  isActive: active,
);

void main() {
  testWidgets('shows upcoming dose and opens its history', (tester) async {
    DoseScheduleModel? opened;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UpcomingDosesCard(
            schedules: [example()],
            now: DateTime.utc(2026, 11, 25),
            onOpenHistory: (schedule) => opened = schedule,
          ),
        ),
      ),
    );
    expect(find.text('Upcoming doses'), findsOneWidget);
    expect(find.textContaining('08:00'), findsWidgets);
    await tester.tap(find.byType(ListTile).first);
    expect(opened?.id, 's1');
  });

  testWidgets('inactive schedule gives empty state', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UpcomingDosesCard(
            schedules: [example(active: false)],
            now: DateTime.utc(2026, 11, 25),
            onOpenHistory: (_) {},
          ),
        ),
      ),
    );
    expect(
      find.text('No upcoming active doses in the next 7 days.'),
      findsOneWidget,
    );
  });
}
