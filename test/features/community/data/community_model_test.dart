import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/community/data/models/community_model.dart';

void main() {
  test('parses community feed counts and author', () {
    final post = CommunityPost.fromJson({
      'id': 'post-1',
      'title': 'Hello',
      'content': 'Welcome',
      'author_username': 'member',
      'comment_count': 2,
      'like_count': 3,
      'dislike_count': 1,
      'created_at': '2026-11-28T10:00:00Z',
    });
    expect(post.authorUsername, 'member');
    expect(post.commentCount, 2);
    expect(post.likeCount, 3);
  });

  test('parses new post without aggregated fields', () {
    final post = CommunityPost.fromJson({
      'id': 'post-2',
      'title': 'Created',
      'content': 'Body',
      'created_at': '2026-11-28T10:00:00Z',
    });
    expect(post.commentCount, 0);
    expect(post.authorUsername, isNull);
  });

  test('parses comment creation response without username', () {
    final comment = CommunityComment.fromJson({
      'id': 'comment-1',
      'content': 'Thanks',
    });
    expect(comment.content, 'Thanks');
    expect(comment.authorUsername, isNull);
  });

  test('rejects invalid post count', () {
    expect(
      () => CommunityPost.fromJson({
        'id': 'post-3',
        'title': 'Title',
        'content': 'Content',
        'like_count': -1,
      }),
      throwsFormatException,
    );
  });

  test('rejects empty comment', () {
    expect(
      () => CommunityComment.fromJson({'id': 'c', 'content': ''}),
      throwsFormatException,
    );
  });
}
