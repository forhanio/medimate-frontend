import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';

/// Parses SSE frame boundaries, including frames split across TCP chunks.
/// Only a complete `post-changed` event causes the UI to refresh.
Stream<String> parseCommunityEvents(Stream<List<int>> input) async* {
  var eventName = '';
  await for (final line
      in input.transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.isEmpty) {
      if (eventName == 'post-changed') yield eventName;
      eventName = '';
    } else if (line.startsWith('event:')) {
      eventName = line.substring(6).trim();
    }
  }
}

class CommunityLiveService {
  const CommunityLiveService(this._client);
  final ApiClient _client;

  /// Automatically reconnects after network failures, with bounded backoff.
  /// Cancellation ends the active HTTP connection; no token goes in the URL.
  Stream<String> watchPost(String postId) async* {
    var retries = 0;
    while (true) {
      final cancel = CancelToken();
      try {
        final response = await _client.getEventStream(
          '/api/community/posts/${Uri.encodeComponent(postId)}/events',
          cancelToken: cancel,
        );
        if (response.data == null) {
          throw const FormatException('Missing Community SSE response');
        }
        retries = 0;
        // Always fetch after connection: missed events are not replayed by SSE.
        yield 'post-changed';
        yield* parseCommunityEvents(response.data!.stream);
      } on DioException catch (error) {
        if (cancel.isCancelled) return;
        final code = error.response?.statusCode;
        if (code == 401 || code == 403 || code == 404 || code == 409) {
          return; // Permission or deleted post: do not reconnect forever.
        }
      } catch (_) {
        if (cancel.isCancelled) return;
      } finally {
        if (!cancel.isCancelled) cancel.cancel('Community stream ended');
      }
      retries = retries < 5 ? retries + 1 : 5;
      final seconds = 1 << (retries - 1); // 1,2,4,8,16,16...
      await Future<void>.delayed(Duration(seconds: seconds));
    }
  }
}
