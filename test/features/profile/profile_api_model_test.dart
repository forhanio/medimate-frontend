import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/profile/data/profile_api_service.dart';

void main() {
  test('reads verified Firebase identity', () {
    final identity = AccountIdentity.fromJson({
      'uid': 'firebase-user-1',
      'email': 'test@example.com',
      'emailVerified': true,
    });
    expect(identity.emailVerified, isTrue);
    expect(identity.uid, 'firebase-user-1');
  });
  test('rejects malformed identity', () {
    expect(
      () => AccountIdentity.fromJson({'uid': '', 'emailVerified': 'true'}),
      throwsFormatException,
    );
  });
  test('reads safe synchronized user fields', () {
    final account = SyncedAccount.fromJson({
      'username': 'fb_generated',
      'email': 'test@example.com',
      'is_verified': true,
    });
    expect(account.username, 'fb_generated');
  });
  test('rejects unexpected API envelope', () {
    expect(
      () => ProfileApiService.readData({'success': false}),
      throwsFormatException,
    );
  });
}
