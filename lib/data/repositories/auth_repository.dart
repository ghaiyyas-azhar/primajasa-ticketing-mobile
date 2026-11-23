import '../../core/api_client.dart';
import '../models/user.dart';

/// Auth endpoint result: authenticated user + Sanctum plain-text token.
class AuthResult {
  const AuthResult({required this.user, required this.token});

  final User user;

  final String token;
}

/// `POST /api/auth/*` + `GET /api/auth/me`.
class AuthRepository {
  AuthRepository(this._client);

  final ApiClient _client;

  Future<AuthResult> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String passwordConfirmation,
    String deviceName = 'mobile',
  }) async {
    final data = await _client.post('/auth/register', data: {
      'name': name,
      'email': email,
      'phone': phone,
      'password': password,
      'password_confirmation': passwordConfirmation,
      'device_name': deviceName,
    });
    return _parseAuthResult(data);
  }

  Future<AuthResult> login({
    required String email,
    required String password,
    String deviceName = 'mobile',
  }) async {
    final data = await _client.post('/auth/login', data: {
      'email': email,
      'password': password,
      'device_name': deviceName,
    });
    return _parseAuthResult(data);
  }

  Future<User> me() async {
    final data = await _client.get('/auth/me');
    return User.fromJson(data as Map<String, dynamic>);
  }

  Future<void> logout() async {
    await _client.post('/auth/logout');
  }

  Future<void> logoutAll() async {
    await _client.post('/auth/logout-all');
  }

  Future<void> forgotPassword(String email) async {
    await _client.post('/auth/forgot-password', data: {'email': email});
  }

  Future<void> resetPassword({
    required String email,
    required String token,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _client.post('/auth/reset-password', data: {
      'email': email,
      'token': token,
      'password': password,
      'password_confirmation': passwordConfirmation,
    });
  }

  AuthResult _parseAuthResult(dynamic data) {
    final map = data as Map<String, dynamic>;
    return AuthResult(
      user: User.fromJson(map['user'] as Map<String, dynamic>),
      token: map['token'] as String? ?? '',
    );
  }
}
