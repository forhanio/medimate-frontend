class CommunityPost {
  const CommunityPost({
    required this.id,
    required this.title,
    required this.content,
    this.authorUsername,
    this.createdAt,
    this.commentCount = 0,
    this.likeCount = 0,
    this.dislikeCount = 0,
  });
  final String id;
  final String title;
  final String content;
  final String? authorUsername;
  final DateTime? createdAt;
  final int commentCount;
  final int likeCount;
  final int dislikeCount;

  factory CommunityPost.fromJson(Map<String, dynamic> json) {
    String text(String key) {
      final v = json[key];
      if (v is! String || v.trim().isEmpty) {
        throw FormatException('Invalid post $key');
      }
      return v;
    }

    int count(String key) {
      final v = json[key];
      if (v == null) return 0; // POST create response has no counts.
      final n = v is int ? v : int.tryParse('$v');
      if (n == null || n < 0) throw FormatException('Invalid $key');
      return n;
    }

    return CommunityPost(
      id: text('id'),
      title: text('title'),
      content: text('content'),
      authorUsername: json['author_username'] is String
          ? json['author_username'] as String
          : null,
      createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
      commentCount: count('comment_count'),
      likeCount: count('like_count'),
      dislikeCount: count('dislike_count'),
    );
  }
}

class CommunityComment {
  const CommunityComment({
    required this.id,
    required this.content,
    this.authorUsername,
    this.createdAt,
  });
  final String id;
  final String content;
  final String? authorUsername;
  final DateTime? createdAt;

  factory CommunityComment.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final content = json['content'];
    if (id is! String ||
        id.isEmpty ||
        content is! String ||
        content.trim().isEmpty) {
      throw const FormatException('Invalid community comment');
    }
    return CommunityComment(
      id: id,
      content: content,
      authorUsername: json['author_username'] is String
          ? json['author_username'] as String
          : null,
      createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
    );
  }
}
