import '../../../../core/network/api_client.dart';
import '../models/community_model.dart';

class CommunityApiService {
  const CommunityApiService(this._client);
  final ApiClient _client;

  static dynamic _data(Object? response) {
    if (response is! Map<String, dynamic> ||
        response['success'] != true ||
        !response.containsKey('data')) {
      throw const FormatException('Invalid community API response');
    }
    return response['data'];
  }

  static Map<String, dynamic> _record(dynamic value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid community record');
    }
    return value;
  }

  static List<T> _list<T>(Object? data, T Function(Map<String, dynamic>) read) {
    if (data is! List) throw const FormatException('Invalid community list');
    return data.map((e) => read(_record(e))).toList(growable: false);
  }

  Future<List<CommunityPost>> listPosts({int offset = 0}) async {
    if (offset < 0) throw ArgumentError.value(offset, 'offset');
    final result = await _client.get(
      '/api/community/posts?limit=20&offset=$offset',
    );
    return _list(_data(result.data), CommunityPost.fromJson);
  }

  Future<CommunityPost> getPost(String id) async {
    final result = await _client.get(
      '/api/community/posts/${Uri.encodeComponent(id)}',
    );
    return CommunityPost.fromJson(_record(_data(result.data)));
  }

  Future<CommunityPost> createPost({
    required String title,
    required String content,
  }) async {
    final result = await _client.post(
      '/api/community/posts',
      data: {'title': title.trim(), 'content': content.trim()},
    );
    return CommunityPost.fromJson(_record(_data(result.data)));
  }

  Future<List<CommunityComment>> listComments(
    String id, {
    int offset = 0,
  }) async {
    if (offset < 0) throw ArgumentError.value(offset, 'offset');
    final result = await _client.get(
      '/api/community/posts/${Uri.encodeComponent(id)}/comments?limit=20&offset=$offset',
    );
    return _list(_data(result.data), CommunityComment.fromJson);
  }

  Future<CommunityComment> createComment(String id, String content) async {
    final result = await _client.post(
      '/api/community/posts/${Uri.encodeComponent(id)}/comments',
      data: {'content': content.trim()},
    );
    return CommunityComment.fromJson(_record(_data(result.data)));
  }

  Future<String> setReaction(String id, String type) async {
    if (type != 'LIKE' && type != 'DISLIKE') {
      throw ArgumentError.value(type, 'type');
    }
    final result = await _client.post(
      '/api/community/posts/${Uri.encodeComponent(id)}/reaction',
      data: {'reaction_type': type},
    );
    final record = _record(_data(result.data));
    final reaction = record['reaction_type'];
    if (reaction != 'LIKE' && reaction != 'DISLIKE') {
      throw const FormatException('Invalid reaction response');
    }
    return reaction as String;
  }

  Future<void> reportContent({
    required String contentType,
    required String contentId,
    required String reason,
  }) async {
    if ((contentType != 'POST' && contentType != 'COMMENT') ||
        contentId.trim().isEmpty ||
        reason.trim().isEmpty ||
        reason.trim().length > 500) {
      throw ArgumentError('Invalid community report');
    }
    final result = await _client.post(
      '/api/community/reports',
      data: {
        'content_type': contentType,
        'content_id': contentId,
        'reason': reason.trim(),
      },
    );
    _data(result.data);
  }
}
