import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/admin/data/models/admin_overview.dart';

void main() {
  test('parses integer and PostgreSQL count-string values', () {
    final overview = AdminOverview.fromJson({
      'users': '2',
      'patients': 3,
      'medicines': '4',
      'prescriptions': 5,
      'dose_schedules': '6',
      'dose_logs': 7,
      'active_pharmacies': '8',
      'community_posts': 9,
    });

    expect(overview.users, 2);
    expect(overview.communityPosts, 9);
  });

  test('rejects missing or negative count values', () {
    expect(
      () => AdminOverview.fromJson({
        'users': -1,
        'patients': 0,
        'medicines': 0,
        'prescriptions': 0,
        'dose_schedules': 0,
        'dose_logs': 0,
        'active_pharmacies': 0,
        'community_posts': 0,
      }),
      throwsFormatException,
    );
  });
}
