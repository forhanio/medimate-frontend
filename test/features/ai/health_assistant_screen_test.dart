import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/ai/data/models/health_assistant_reply.dart';
import 'package:medimate_app/features/ai/data/services/health_assistant_api_service.dart';
import 'package:medimate_app/features/ai/presentation/screens/health_assistant_screen.dart';
import 'package:mocktail/mocktail.dart';

class MockApiClient extends Mock implements ApiClient {}

class FakeHealthAssistantApiService implements HealthAssistantApiService {
  int calls = 0;
  String? submittedQuestion;

  @override
  Future<HealthAssistantReply> ask(String message) async {
    calls++;
    submittedQuestion = message;
    return const HealthAssistantReply(
      answer: 'Please discuss personal concerns with a clinician.',
      disclaimer: 'General information only.',
      model: 'test-model',
    );
  }
}

class FailingThenSuccessHealthAssistantApiService
    extends FakeHealthAssistantApiService {
  @override
  Future<HealthAssistantReply> ask(String message) async {
    calls++;
    submittedQuestion = message;
    if (calls == 1) throw StateError('provider unavailable');
    return const HealthAssistantReply(
      answer: 'Please discuss personal concerns with a clinician.',
      disclaimer: 'General information only.',
      model: 'test-model',
    );
  }
}

void main() {
  test('sends the AI consent header on the provider request', () async {
    const path = '/api/ai/health-assistant';
    final client = MockApiClient();
    final service = HealthAssistantApiService(client);
    when(
      () => client.post(
        path,
        data: {'message': 'General health question'},
        headers: {'X-MediMate-AI-Consent': '1'},
      ),
    ).thenAnswer(
      (_) async => Response(
        requestOptions: RequestOptions(path: path),
        data: {
          'success': true,
          'data': {
            'answer': 'General information.',
            'disclaimer': 'General information only.',
            'model': 'test-model',
          },
        },
      ),
    );

    expect((await service.ask('General health question')).model, 'test-model');
  });

  testWidgets('requires provider consent before sending a question', (
    tester,
  ) async {
    final service = FakeHealthAssistantApiService();
    await tester.pumpWidget(
      MaterialApp(home: HealthAssistantScreen(apiService: service)),
    );

    await tester.enterText(
      find.byType(TextField),
      'What is a medicine expiry date?',
    );
    await tester.tap(find.byTooltip('Send question'));
    await tester.pumpAndSettle();

    expect(find.text('Send question to AI provider?'), findsOneWidget);
    expect(service.calls, 0);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(service.calls, 0);
  });

  testWidgets('sends only after consent and displays the provider answer', (
    tester,
  ) async {
    final service = FakeHealthAssistantApiService();
    await tester.pumpWidget(
      MaterialApp(home: HealthAssistantScreen(apiService: service)),
    );

    await tester.enterText(
      find.byType(TextField),
      'What is a medicine expiry date?',
    );
    await tester.tap(find.byTooltip('Send question'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(service.calls, 1);
    expect(service.submittedQuestion, 'What is a medicine expiry date?');
    expect(
      find.textContaining('Please discuss personal concerns with a clinician.'),
      findsOneWidget,
    );
    expect(find.textContaining('General information only.'), findsOneWidget);
  });

  testWidgets('keeps a failed question available for an explicit retry', (
    tester,
  ) async {
    final service = FailingThenSuccessHealthAssistantApiService();
    const question = 'What is a medicine expiry date?';
    await tester.pumpWidget(
      MaterialApp(home: HealthAssistantScreen(apiService: service)),
    );

    await tester.enterText(find.byType(TextField), question);
    await tester.tap(find.byTooltip('Send question'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(service.calls, 1);
    expect(
      find.text('Unable to contact the AI assistant. Please retry.'),
      findsOneWidget,
    );
    expect(find.text('Retry question'), findsOneWidget);
    expect(find.text(question), findsOneWidget);

    await tester.tap(find.text('Retry question'));
    await tester.pumpAndSettle();

    expect(service.calls, 2);
    expect(service.submittedQuestion, question);
    expect(
      find.text('Unable to contact the AI assistant. Please retry.'),
      findsNothing,
    );
    expect(find.text(question), findsOneWidget);
    expect(
      find.textContaining('Please discuss personal concerns with a clinician.'),
      findsOneWidget,
    );
  });
}
