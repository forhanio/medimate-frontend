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

  /// Synchronizes the Firebase-authenticated user with PostgreSQL.
  ///
  /// The backend obtains the Firebase UID from the verified ID token.
  /// Returns the stable internal PostgreSQL user UUID.
  Future<String> syncMe() async {
    final response = await _apiClient.post('/api/auth/sync');
    final body = response.data;

    if (body is! Map<String, dynamic> ||
        body['success'] != true ||
        body['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid profile synchronization response');
    }

    final data = body['data'] as Map<String, dynamic>;
    final id = data['id'];

    if (id is! String || id.isEmpty) {
      throw const FormatException('PostgreSQL user ID missing');
    }

    return id;
  }

  Future<bool> checkUsernameAvailability(String username) async {
    final response = await _apiClient.get(
      '/api/auth/username-availability?username=${Uri.encodeQueryComponent(username)}',
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['success'] != true ||
        body['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid username availability response');
    }
    final data = body['data'] as Map<String, dynamic>;
    if (data['username'] != username || data['available'] is! bool) {
      throw const FormatException('Invalid username availability data');
    }
    return data['available'] as bool;
  }

  Future<String> claimUsername(String username) async {
    final response = await _apiClient.patch(
      '/api/auth/username',
      data: {'username': username},
    );
    final body = response.data;
    if (body is! Map<String, dynamic> ||
        body['success'] != true ||
        body['data'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid username claim response');
    }
    final data = body['data'] as Map<String, dynamic>;
    if (data['username'] is! String || data['username'] != username) {
      throw const FormatException('Username claim was not confirmed');
    }
    return data['username'] as String;
  }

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
