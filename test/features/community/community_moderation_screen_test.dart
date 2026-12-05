import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:medimate_app/core/network/api_client.dart';
import 'package:medimate_app/features/auth/data/services/firebase_auth_service.dart';
import 'package:medimate_app/features/community/data/models/community_model.dart';
import 'package:medimate_app/features/community/data/services/community_api_service.dart';
import 'package:medimate_app/features/community/presentation/screens/community_post_details_screen.dart';

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

class FakeCommunityApiService extends CommunityApiService {
  FakeCommunityApiService()
    : super(
        ApiClient(
          authService: FirebaseAuthService(firebaseAuth: MockFirebaseAuth()),
        ),
      );

  final List<String> reports = [];

  @override
  Future<CommunityPost> getPost(String id) async => const CommunityPost(
    id: 'post-1',
    title: 'Post title',
    content: 'Post body',
  );

  @override
  Future<List<CommunityComment>> listComments(
    String id, {
    int offset = 0,
  }) async => const [
    CommunityComment(id: 'comment-1', content: 'Comment body'),
  ];

  @override
  Future<void> reportContent({
    required String contentType,
    required String contentId,
    required String reason,
  }) async {
    reports.add('$contentType:$contentId:${reason.trim()}');
  }
}

void main() {
  testWidgets('member can submit a report for a community post', (
    tester,
  ) async {
    final service = FakeCommunityApiService();
    await tester.pumpWidget(
      MaterialApp(
        home: CommunityPostDetailsScreen(
          postId: 'post-1',
          apiService: service,
          liveEvents: const Stream.empty(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Report post'));
    await tester.pumpAndSettle();
    final reasonField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(reasonField, 'Unsafe medical advice');
    await tester.tap(find.text('Submit report'));
    await tester.pumpAndSettle();

    expect(service.reports, ['POST:post-1:Unsafe medical advice']);
    expect(find.text('Report sent to the moderation team.'), findsOneWidget);
  });
}
