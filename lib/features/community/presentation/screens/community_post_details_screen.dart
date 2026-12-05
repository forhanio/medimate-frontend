import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/models/community_model.dart';
import '../../data/services/community_api_service.dart';
import '../../data/services/community_live_service.dart';

class CommunityPostDetailsScreen extends StatefulWidget {
  const CommunityPostDetailsScreen({
    super.key,
    required this.postId,
    this.apiService,
    this.liveEvents,
  });
  final String postId;
  final CommunityApiService? apiService;

  /// Optional stream injection for widget tests.
  final Stream<String>? liveEvents;
  @override
  State<CommunityPostDetailsScreen> createState() =>
      _CommunityPostDetailsScreenState();
}

class _CommunityPostDetailsScreenState extends State<CommunityPostDetailsScreen>
    with WidgetsBindingObserver {
  late final CommunityApiService _api =
      widget.apiService ??
      CommunityApiService(ApiClient(authService: FirebaseAuthService()));
  StreamSubscription<String>? _liveSubscription;
  Timer? _liveRefreshTimer;
  bool _quietRefreshing = false;
  bool _quietRefreshPending = false;
  bool _foreground = true;
  final _comment = TextEditingController();
  CommunityPost? _post;
  List<CommunityComment> _comments = const [];
  String? _error;
  bool _loading = true;
  bool _saving = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _epoch = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _startLive();
  }

  void _startLive() {
    _liveSubscription?.cancel();
    _liveSubscription =
        (widget.liveEvents ??
                CommunityLiveService(
                  ApiClient(authService: FirebaseAuthService()),
                ).watchPost(widget.postId))
            .listen(
              (event) {
                if (event == 'post-changed' && mounted && _foreground) {
                  _scheduleQuietRefresh();
                }
              },
              onError: (Object _) {
                // Manual refresh remains available while reconnecting.
              },
            );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_foreground == foreground) return;
    _foreground = foreground;
    if (!foreground) {
      _liveRefreshTimer?.cancel();
      _liveSubscription?.cancel();
      _liveSubscription = null;
    } else {
      _startLive();
      _scheduleQuietRefresh(); // Catch up after events missed in background.
    }
  }

  void _scheduleQuietRefresh() {
    if (!mounted || !_foreground) return;
    _quietRefreshPending = true;
    _liveRefreshTimer?.cancel();
    _liveRefreshTimer = Timer(const Duration(milliseconds: 350), () {
      _refreshQuietly();
    });
  }

  /// Keep the already visible UI and previously loaded comment pages intact.
  /// Changes are re-read from PostgreSQL through the existing REST endpoints.
  Future<void> _refreshQuietly() async {
    if (!mounted || !_foreground || !_quietRefreshPending) return;
    if (_quietRefreshing || _loading || _loadingMore || _saving) {
      _liveRefreshTimer?.cancel();
      _liveRefreshTimer = Timer(const Duration(milliseconds: 400), () {
        _refreshQuietly();
      });
      return;
    }
    _quietRefreshPending = false;
    _quietRefreshing = true;
    final epoch = _epoch;
    final count = _comments.length;
    try {
      final post = await _api.getPost(widget.postId);
      final comments = <CommunityComment>[];
      final pageCount = (count <= 20 ? 1 : (count + 19) ~/ 20);
      var lastPageLength = 0;
      for (var page = 0; page < pageCount; page++) {
        final chunk = await _api.listComments(widget.postId, offset: page * 20);
        comments.addAll(chunk);
        lastPageLength = chunk.length;
        if (chunk.length < 20) break;
      }
      if (!mounted || epoch != _epoch || !_foreground) return;
      setState(() {
        _post = post;
        _comments = comments;
        _hasMore = lastPageLength == 20;
      });
    } catch (_) {
      // Transient SSE refresh failures must not replace the existing screen.
      // Manual refresh is available; subsequent events trigger another attempt.
    } finally {
      _quietRefreshing = false;
      if (_quietRefreshPending && mounted && _foreground) {
        _scheduleQuietRefresh();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _liveRefreshTimer?.cancel();
    _liveSubscription?.cancel();
    _epoch++;
    _comment.dispose();
    super.dispose();
  }

  String _message(Object error) {
    if (error is DioException) {
      return switch (error.response?.statusCode) {
        401 => 'Please sign in again.',
        403 => 'Email verification required.',
        404 => 'This post is no longer available.',
        409 => 'Synchronize your account or check whether this item was already reported.',
        422 => 'Invalid input. Please check your text.',
        _ => 'Community request failed. Please retry.',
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
      final post = await _api.getPost(widget.postId);
      final comments = await _api.listComments(widget.postId);
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _post = post;
        _comments = comments;
        _hasMore = comments.length == 20;
      });
    } catch (error) {
      if (mounted && epoch == _epoch) setState(() => _error = _message(error));
    } finally {
      if (mounted && epoch == _epoch) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    final epoch = _epoch;
    setState(() => _loadingMore = true);
    try {
      final more = await _api.listComments(
        widget.postId,
        offset: _comments.length,
      );
      if (!mounted || epoch != _epoch) return;
      setState(() {
        _comments = [..._comments, ...more];
        _hasMore = more.length == 20;
      });
    } catch (error) {
      if (mounted && epoch == _epoch) _snack(_message(error));
    } finally {
      if (mounted && epoch == _epoch) setState(() => _loadingMore = false);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _send() async {
    final value = _comment.text.trim();
    if (value.isEmpty || value.length > 2000 || _saving) return;
    setState(() => _saving = true);
    try {
      await _api.createComment(widget.postId, value);
      _comment.clear();
      await _load(); // refresh counts and author details
    } catch (error) {
      if (mounted) _snack(_message(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _react(String type) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _api.setReaction(widget.postId, type);
      await _load();
    } catch (error) {
      if (mounted) _snack(_message(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reportItem(String type, String id) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _ReportReasonDialog(contentType: type),
    );
    if (reason == null) return;
    if (reason.trim().isEmpty) {
      _snack('Please provide a reason for the report.');
      return;
    }
    setState(() => _saving = true);
    try {
      await _api.reportContent(
        contentType: type,
        contentId: id,
        reason: reason,
      );
      if (mounted) _snack('Report sent to the moderation team.');
    } catch (error) {
      if (mounted) _snack(_message(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Community Post'),
      actions: [
        IconButton(
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh post',
        ),
        IconButton(
          onPressed: _saving || _post == null
              ? null
              : () => _reportItem('POST', _post!.id),
          icon: const Icon(Icons.flag_outlined),
          tooltip: 'Report post',
        ),
      ],
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, textAlign: TextAlign.center),
                OutlinedButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          )
        : _post == null
        ? const Center(child: Text('Post not found'))
        : Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        _post!.title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 6),
                      Text('Posted by ${_post!.authorUsername ?? 'Member'}'),
                      const SizedBox(height: 16),
                      Text(_post!.content),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _saving ? null : () => _react('LIKE'),
                            icon: const Icon(Icons.thumb_up_alt_outlined),
                            label: Text('${_post!.likeCount} Like'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _saving ? null : () => _react('DISLIKE'),
                            icon: const Icon(Icons.thumb_down_alt_outlined),
                            label: Text('${_post!.dislikeCount} Dislike'),
                          ),
                        ],
                      ),
                      const Divider(),
                      Text(
                        'Comments (${_post!.commentCount})',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (_comments.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Text('No comments yet.'),
                        ),
                      for (final comment in _comments)
                        ListTile(
                          leading: const Icon(Icons.comment_outlined),
                          title: Text(comment.content),
                          subtitle: Text(comment.authorUsername ?? 'Member'),
                          trailing: IconButton(
                            tooltip: 'Report comment',
                            onPressed: _saving
                                ? null
                                : () => _reportItem('COMMENT', comment.id),
                            icon: const Icon(Icons.flag_outlined),
                          ),
                        ),
                      if (_hasMore)
                        OutlinedButton(
                          onPressed: _loadingMore ? null : _loadMore,
                          child: Text(
                            _loadingMore ? 'Loading...' : 'Load more comments',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _comment,
                          maxLength: 2000,
                          minLines: 1,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            hintText: 'Write a comment',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _saving ? null : _send,
                        icon: const Icon(Icons.send),
                        tooltip: 'Send comment',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
  );
}

class _ReportReasonDialog extends StatefulWidget {
  const _ReportReasonDialog({required this.contentType});

  final String contentType;

  @override
  State<_ReportReasonDialog> createState() => _ReportReasonDialogState();
}

class _ReportReasonDialogState extends State<_ReportReasonDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Report ${widget.contentType.toLowerCase()}'),
    content: TextField(
      controller: _reason,
      autofocus: true,
      maxLength: 500,
      maxLines: 4,
      decoration: const InputDecoration(
        labelText: 'Reason',
        hintText: 'Explain why this content should be reviewed',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _reason.text),
        child: const Text('Submit report'),
      ),
    ],
  );
}
