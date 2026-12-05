import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/home/presentation/widgets/todays_doses_panel.dart';

void main() {
  testWidgets('dashboard does not call network until refresh', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TodaysDosesPanel(
            loadDoses: () async {
              calls++;
              return [];
            },
          ),
        ),
      ),
    );
    expect(calls, 0);
    expect(
      find.text('Tap refresh to load today’s upcoming doses.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('today-doses-refresh')));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('No upcoming doses left today.'), findsOneWidget);
  });

  testWidgets('dashboard renders safe retry on loader failure', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TodaysDosesPanel(
            loadDoses: () async => throw StateError('private secret'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('today-doses-refresh')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('today-doses-error')), findsOneWidget);
    expect(find.textContaining('private secret'), findsNothing);
  });
}
