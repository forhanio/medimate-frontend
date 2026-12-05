import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/models/community_model.dart';
import '../../data/services/community_api_service.dart';

class CommunityFeedScreen extends StatefulWidget {
  const CommunityFeedScreen({super.key, this.apiService});
  final CommunityApiService? apiService;
  @override
  State<CommunityFeedScreen> createState() => _CommunityFeedScreenState();
}

class _CommunityFeedScreenState extends State<CommunityFeedScreen> {
  late final CommunityApiService _api =
      widget.apiService ??
      CommunityApiService(ApiClient(authService: FirebaseAuthService()));
  List<CommunityPost> _posts = const [];
  bool _loading = true;
  bool _moreLoading = false;
  bool _hasMore = true;
  String? _error;
  int _epoch = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _epoch++;
    super.dispose();
  }

  String _message(Object error) {
    if (error is DioException) {
      return switch (error.response?.statusCode) {
        401 => 'Session expired. Sign in again.',
        403 => 'Verify your email to use Community.',
        409 => 'Synchronize your account on Home first.',
        _ => 'Unable to load Community. Check your connection.',
      };
    }
    return 'Unable to read Community data.';
  }

  Future<void> _load() async {
    final epoch = ++_epoch;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final posts = await _api.listPosts();
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _posts = posts;
        _hasMore = posts.length == 20;
      });
    } catch (error) {
      if (!mounted || epoch != _epoch) return;
      setState(() => _error = _message(error));
    } finally {
      if (mounted && epoch == _epoch) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _moreLoading || !_hasMore) return;
    final epoch = _epoch;
    setState(() => _moreLoading = true);
    try {
      final more = await _api.listPosts(offset: _posts.length);
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _posts = [..._posts, ...more];
        _hasMore = more.length == 20;
      });
    } catch (error) {
      if (mounted && epoch == _epoch) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_message(error))));
      }
    } finally {
      if (mounted && epoch == _epoch) setState(() => _moreLoading = false);
    }
  }

  Future<void> _newPost() async {
    final created = await context.push<bool>(AppRoutes.communityNewPost);
    if (mounted && created == true) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Community'),
      actions: [
        IconButton(
          tooltip: 'Refresh posts',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _newPost,
      icon: const Icon(Icons.add),
      label: const Text('New Post'),
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          )
        : _posts.isEmpty
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.forum_outlined, size: 56),
                const SizedBox(height: 12),
                const Text('No community posts yet'),
                const SizedBox(height: 12),
                TextButton(onPressed: _load, child: const Text('Refresh')),
              ],
            ),
          )
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 90),
              itemCount: _posts.length + (_hasMore ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == _posts.length) {
                  return Padding(
                    padding: const EdgeInsets.all(16),
                    child: OutlinedButton(
                      onPressed: _moreLoading ? null : _loadMore,
                      child: Text(_moreLoading ? 'Loading...' : 'Load more'),
                    ),
                  );
                }
                final post = _posts[index];
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: ListTile(
                    title: Text(post.title),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 6),
                        Text(
                          post.content,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${post.authorUsername ?? 'Member'} · '
                          '${post.likeCount} likes · ${post.commentCount} comments',
                        ),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await context.push(AppRoutes.communityPost(post.id));
                      if (context.mounted) await _load();
                    },
                  ),
                );
              },
            ),
          ),
  );
}
