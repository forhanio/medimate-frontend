import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/community/data/models/community_model.dart';
import 'package:medimate_app/features/community/data/services/community_api_service.dart';
import 'package:medimate_app/features/community/presentation/screens/community_feed_screen.dart';

class FakeCommunityFeedApi implements CommunityApiService {
  FakeCommunityFeedApi(this.pages);
  final Map<int, List<CommunityPost>> pages;
  final offsets = <int>[];

  @override
  Future<List<CommunityPost>> listPosts({int offset = 0}) async {
    offsets.add(offset);
    return pages[offset] ?? const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CommunityPost testPost(int index) => CommunityPost(
  id: 'post-$index',
  title: 'Post $index',
  content: 'Community post content $index',
  authorUsername: 'member_$index',
);

void main() {
  testWidgets('loads another page using the current item count as offset', (
    tester,
  ) async {
    final api = FakeCommunityFeedApi({
      0: List.generate(20, testPost),
      20: [testPost(20)],
    });

    await tester.pumpWidget(
      MaterialApp(home: CommunityFeedScreen(apiService: api)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Post 0'), findsOneWidget);
    expect(api.offsets, [0]);

    await tester.scrollUntilVisible(
      find.text('Load more'),
      250,
      scrollable: find.byType(Scrollable),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();

    expect(find.text('Post 20'), findsOneWidget);
    expect(api.offsets, [0, 20]);
  });
}
