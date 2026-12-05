import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/home/data/todays_dose_tracking_loader.dart';
import 'package:medimate_app/features/home/presentation/widgets/todays_dose_tracking_panel.dart';

void main() {
  final now = DateTime.utc(2026, 11, 25, 14);
  TodayTrackingDose dose({String? status, bool future = false}) =>
      TodayTrackingDose(
        medicineName: 'Test medicine',
        scheduleId: 'schedule-test',
        whenUtc: now.add(Duration(minutes: future ? 5 : -5)),
        amount: 1,
        unit: 'tablet',
        status: status,
      );

  Future<void> show(
    WidgetTester tester, {
    required Future<List<TodayTrackingDose>> Function() load,
    required Future<void> Function(TodayTrackingDose, String) record,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TodaysDoseTrackingPanel(
              loadDoses: load,
              recordOutcome: record,
              now: () => now,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('does not query until explicit refresh', (tester) async {
    var calls = 0;
    await show(
      tester,
      load: () async {
        calls++;
        return [];
      },
      record: (_, _) async {},
    );
    expect(calls, 0);
    await tester.tap(find.byKey(const Key('tracking-refresh')));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('No active scheduled doses for today.'), findsOneWidget);
  });

  testWidgets('TAKEN writes exact scheduled occurrence once', (tester) async {
    var calls = 0;
    DateTime? recordedAt;
    await show(
      tester,
      load: () async => [dose()],
      record: (entry, status) async {
        calls++;
        expect(status, 'TAKEN');
        recordedAt = entry.whenUtc;
      },
    );
    await tester.tap(find.byKey(const Key('tracking-refresh')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Taken'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm taken dose'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(recordedAt, now.subtract(const Duration(minutes: 5)));
    expect(find.text('TAKEN'), findsOneWidget);
    expect(find.text('Taken'), findsNothing);
  });

  testWidgets('future occurrence cannot be marked early', (tester) async {
    var calls = 0;
    await show(
      tester,
      load: () async => [dose(future: true)],
      record: (_, _) async {
        calls++;
      },
    );
    await tester.tap(find.byKey(const Key('tracking-refresh')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Upcoming — available'), findsOneWidget);
    expect(find.text('Taken'), findsNothing);
    expect(calls, 0);
  });

  testWidgets('recorded occurrence cannot be written again', (tester) async {
    var calls = 0;
    await show(
      tester,
      load: () async => [dose(status: 'SKIPPED')],
      record: (_, _) async {
        calls++;
      },
    );
    await tester.tap(find.byKey(const Key('tracking-refresh')));
    await tester.pumpAndSettle();
    expect(find.text('SKIPPED'), findsOneWidget);
    expect(find.text('Taken'), findsNothing);
    expect(calls, 0);
  });

  testWidgets('loader failure never leaks exception message', (tester) async {
    await show(
      tester,
      load: () async => throw StateError('secret data'),
      record: (_, _) async {},
    );
    await tester.tap(find.byKey(const Key('tracking-refresh')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tracking-error')), findsOneWidget);
    expect(find.textContaining('secret data'), findsNothing);
  });
}
