import '../../../core/network/api_client.dart';

class AccountIdentity {
  const AccountIdentity({
    required this.uid,
    required this.email,
    required this.emailVerified,
  });

  final String uid;
  final String? email;
  final bool emailVerified;

  factory AccountIdentity.fromJson(Map<String, dynamic> json) {
    final uid = json['uid'];
    final email = json['email'];
    final verified = json['emailVerified'];
    if (uid is! String ||
        uid.trim().isEmpty ||
        (email != null && email is! String) ||
        verified is! bool) {
      throw const FormatException('Invalid account identity response');
    }
    return AccountIdentity(
      uid: uid,
      email: email as String?,
      emailVerified: verified,
    );
  }
}

class SyncedAccount {
  const SyncedAccount({
    required this.username,
    required this.email,
    required this.verified,
  });

  final String username;
  final String email;
  final bool verified;

  factory SyncedAccount.fromJson(Map<String, dynamic> json) {
    final username = json['username'];
    final email = json['email'];
    final verified = json['is_verified'];
    if (username is! String ||
        username.isEmpty ||
        email is! String ||
        email.isEmpty ||
        verified is! bool) {
      throw const FormatException('Invalid synchronized account response');
    }
    return SyncedAccount(username: username, email: email, verified: verified);
  }
}

class ProfileApiService {
  const ProfileApiService(this._client);
  final ApiClient _client;

  static Map<String, dynamic> readData(dynamic response) {
    if (response is! Map<String, dynamic> ||
        response['success'] != true ||
        response['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid profile API response');
    }
    return response['data'] as Map<String, dynamic>;
  }

  Future<AccountIdentity> getMe() async {
    final response = await _client.get('/api/auth/me');
    return AccountIdentity.fromJson(readData(response.data));
  }

  Future<SyncedAccount> syncMe() async {
    final response = await _client.post('/api/auth/sync');
    return SyncedAccount.fromJson(readData(response.data));
  }
}
