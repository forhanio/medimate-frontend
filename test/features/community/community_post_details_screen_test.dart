import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/community/data/models/community_model.dart';
import 'package:medimate_app/features/community/data/services/community_api_service.dart';
import 'package:medimate_app/features/community/presentation/screens/community_post_details_screen.dart';

class FakeCommunityDetailsApi implements CommunityApiService {
  CommunityPost post = const CommunityPost(
    id: 'post-1',
    title: 'Post title',
    content: 'Post body',
  );
  List<CommunityComment> comments = const [
    CommunityComment(id: 'comment-1', content: 'Existing comment'),
  ];
  final sentComments = <String>[];
  final reactions = <String>[];

  @override
  Future<CommunityPost> getPost(String id) async => post;

  @override
  Future<List<CommunityComment>> listComments(
    String id, {
    int offset = 0,
  }) async => comments.skip(offset).take(20).toList(growable: false);

  @override
  Future<CommunityComment> createComment(String id, String content) async {
    sentComments.add(content);
    final comment = CommunityComment(
      id: 'comment-${comments.length + 1}',
      content: content,
    );
    comments = [...comments, comment];
    post = CommunityPost(
      id: post.id,
      title: post.title,
      content: post.content,
      commentCount: comments.length,
      likeCount: post.likeCount,
      dislikeCount: post.dislikeCount,
    );
    return comment;
  }

  @override
  Future<String> setReaction(String id, String type) async {
    reactions.add(type);
    post = CommunityPost(
      id: post.id,
      title: post.title,
      content: post.content,
      commentCount: post.commentCount,
      likeCount: type == 'LIKE' ? post.likeCount + 1 : post.likeCount,
      dislikeCount: type == 'DISLIKE'
          ? post.dislikeCount + 1
          : post.dislikeCount,
    );
    return type;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('posts comments and reactions and refreshes live updates', (
    tester,
  ) async {
    final api = FakeCommunityDetailsApi();
    final events = StreamController<String>.broadcast();
    addTearDown(events.close);

    await tester.pumpWidget(
      MaterialApp(
        home: CommunityPostDetailsScreen(
          postId: 'post-1',
          apiService: api,
          liveEvents: events.stream,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'A helpful comment');
    await tester.tap(find.byTooltip('Send comment'));
    await tester.pumpAndSettle();

    expect(api.sentComments, ['A helpful comment']);
    expect(find.text('A helpful comment'), findsOneWidget);

    await tester.tap(find.text('0 Like'));
    await tester.pumpAndSettle();
    expect(api.reactions, ['LIKE']);
    expect(find.text('1 Like'), findsOneWidget);

    api.post = const CommunityPost(
      id: 'post-1',
      title: 'Updated title',
      content: 'Updated post body',
      commentCount: 2,
      likeCount: 4,
    );
    api.comments = const [
      CommunityComment(id: 'comment-1', content: 'Existing comment'),
      CommunityComment(id: 'comment-2', content: 'Live comment'),
    ];
    events.add('post-changed');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Updated title'), findsOneWidget);
    expect(find.text('Live comment'), findsOneWidget);
    expect(find.text('4 Like'), findsOneWidget);
  });
}
