import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/admin/data/models/admin_moderation.dart';
import 'package:medimate_app/features/admin/data/models/admin_overview.dart';
import 'package:medimate_app/features/admin/data/services/admin_api_service.dart';
import 'package:medimate_app/features/admin/presentation/screens/admin_dashboard_screen.dart';

class FakeAdminApiService implements AdminApiService {
  FakeAdminApiService({
    this.result,
    this.failure,
    this.reports = const [],
    this.audit = const [],
    this.accounts = const [],
  });
  final AdminOverview? result;
  final Object? failure;
  final List<AdminModerationReport> reports;
  final List<AdminAuditEntry> audit;
  List<AdminAccount> accounts;
  final List<String> decisions = [];
  final List<String> visibilityChanges = [];
  final List<String> userChanges = [];

  @override
  Future<AdminOverview> getOverview() async {
    if (failure != null) throw failure!;
    return result!;
  }

  @override
  Future<List<AdminModerationReport>> getOpenReports() async => reports;

  @override
  Future<List<AdminAuditEntry>> getAuditLog() async => audit;

  @override
  Future<List<AdminAccount>> searchAccounts(String query) async => accounts;

  @override
  Future<void> setUserStatus({
    required String userId,
    required String status,
    required String note,
  }) async {
    userChanges.add('$userId:$status:$note');
    accounts = [
      for (final account in accounts)
        if (account.id == userId)
          AdminAccount(
            id: account.id,
            username: account.username,
            status: status,
            createdAt: account.createdAt,
          )
        else
          account,
    ];
  }

  @override
  Future<void> resolveReport(
    String reportId, {
    required String decision,
    String? note,
  }) async {
    decisions.add('$reportId:$decision');
  }

  @override
  Future<void> setContentVisibility({
    required String contentType,
    required String contentId,
    required String status,
  }) async {
    visibilityChanges.add('$contentType:$contentId:$status');
  }
}

const testOverview = AdminOverview(
  users: 2,
  patients: 3,
  medicines: 4,
  prescriptions: 5,
  doseSchedules: 6,
  doseLogs: 7,
  activePharmacies: 8,
  communityPosts: 9,
);

Finder get dashboardScrollView => find.descendant(
  of: find.byType(ListView),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  ),
);

void main() {
  testWidgets('shows aggregate dashboard metrics after authorization', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AdminDashboardScreen(
          apiService: FakeAdminApiService(result: testOverview),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Operational totals'), findsOneWidget);
    expect(find.text('Users'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();

    expect(find.text('Community posts'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
  });

  testWidgets('does not show counts when server denies administrator access', (
    tester,
  ) async {
    final requestOptions = RequestOptions(path: '/api/admin/overview');
    await tester.pumpWidget(
      MaterialApp(
        home: AdminDashboardScreen(
          apiService: FakeAdminApiService(
            failure: DioException(
              requestOptions: requestOptions,
              response: Response<dynamic>(
                requestOptions: requestOptions,
                statusCode: 403,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('not authorized'), findsOneWidget);
    expect(find.text('Operational totals'), findsNothing);
  });

  testWidgets('admin can hide reported content and restore it from audit', (
    tester,
  ) async {
    final service = FakeAdminApiService(
      result: testOverview,
      reports: [
        AdminModerationReport(
          reportId: 'report-1',
          contentType: 'POST',
          contentId: 'post-1',
          reason: 'Unsafe advice',
          content: 'Post content',
          createdAt: DateTime.utc(2026),
          contentTitle: 'Post title',
        ),
      ],
      audit: [
        AdminAuditEntry(
          id: 'audit-1',
          action: 'HIDE_POST',
          targetType: 'POST',
          targetId: 'post-2',
          createdAt: DateTime.utc(2026),
          reason: 'Previously reviewed',
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: AdminDashboardScreen(apiService: service)),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Hide content'),
      300,
      scrollable: dashboardScrollView,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide content'));
    await tester.pumpAndSettle();
    expect(service.decisions, ['report-1:HIDE']);

    await tester.scrollUntilVisible(
      find.text('Restore'),
      300,
      scrollable: dashboardScrollView,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(service.visibilityChanges, ['POST:post-2:VISIBLE']);
  });

  testWidgets('admin can search and suspend an account with an audit reason', (
    tester,
  ) async {
    final service = FakeAdminApiService(
      result: testOverview,
      accounts: [
        AdminAccount(
          id: 'user-1',
          username: 'member_1',
          status: 'ACTIVE',
          createdAt: DateTime.utc(2026),
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: AdminDashboardScreen(apiService: service)),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('User account moderation'),
      300,
      scrollable: dashboardScrollView,
    );
    await tester.enterText(find.byType(TextField), 'member_1');
    await tester.tap(find.byTooltip('Search accounts'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Suspend'),
      300,
      scrollable: dashboardScrollView,
    );
    await tester.tap(find.text('Suspend'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Repeated abuse');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(service.userChanges, ['user-1:SUSPENDED:Repeated abuse']);
    expect(find.text('Account status: SUSPENDED'), findsOneWidget);

    await tester.ensureVisible(find.text('Restore'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Appeal accepted');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(service.userChanges, [
      'user-1:SUSPENDED:Repeated abuse',
      'user-1:ACTIVE:Appeal accepted',
    ]);
    expect(find.text('Account status: ACTIVE'), findsOneWidget);
  });
}
