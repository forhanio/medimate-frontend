import '../../../../core/network/api_client.dart';

class AuthenticatedUser {
  const AuthenticatedUser({
    required this.uid,
    required this.email,
    required this.emailVerified,
  });

  final String uid;
  final String? email;
  final bool emailVerified;
}

class AuthApiService {
  const AuthApiService(this._apiClient);

  final ApiClient _apiClient;

  Future<AuthenticatedUser> getMe() async {
    final response = await _apiClient.get('/api/auth/me');
    final body = response.data;

    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw const FormatException('Invalid authentication API response');
    }

    final data = body['data'];

    if (data is! Map<String, dynamic> ||
        data['uid'] is! String ||
        (data['uid'] as String).isEmpty ||
        data['emailVerified'] is! bool ||
        (data['email'] != null && data['email'] is! String)) {
      throw const FormatException('Invalid authenticated user data');
    }

    return AuthenticatedUser(
      uid: data['uid'] as String,
      email: data['email'] as String?,
      emailVerified: data['emailVerified'] as bool,
    );
  }
}
