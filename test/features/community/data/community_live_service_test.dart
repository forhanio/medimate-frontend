import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/community/data/services/community_live_service.dart';

void main() {
  test('parses frames split across network chunks', () async {
    final events = await parseCommunityEvents(
      Stream.fromIterable([
        utf8.encode('event: ready\ndata: {}\n\nevent: post-'),
        utf8.encode('changed\ndata: {"type":"comment"}\n\n'),
      ]),
    ).toList();
    expect(events, ['post-changed']);
  });

  test('ignores keepalives and unrelated event types', () async {
    final events = await parseCommunityEvents(
      Stream.value(utf8.encode(': keepalive\n\nevent: ready\ndata: {}\n\n')),
    ).toList();
    expect(events, isEmpty);
  });

  test('reacts once to each complete post-changed frame', () async {
    final events = await parseCommunityEvents(
      Stream.value(
        utf8.encode(
          'event: post-changed\ndata: {"type":"reaction"}\n\n'
          'event: post-changed\ndata: {"type":"comment"}\n\n',
        ),
      ),
    ).toList();
    expect(events, ['post-changed', 'post-changed']);
  });
}
