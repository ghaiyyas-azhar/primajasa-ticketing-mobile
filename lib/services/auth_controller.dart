import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/app_storage.dart';
import '../data/models/user.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/notification_repository.dart';
import '../services/fcm_service.dart';

enum AuthStatus { unknown, authenticating, authenticated, unauthenticated }

/// Session state: owns the Sanctum token + current user and exposes
/// register/login/logout. Wires the API client's global 401 handler so any
/// stale token logs the user out app-wide.
class AuthController extends ChangeNotifier {
  AuthController(this._client, this._repository, {this.notifications}) {
    _client.onUnauthorized = _handleUnauthorized;
  }

  final ApiClient _client;
  final AuthRepository _repository;
  final NotificationRepository? notifications;

  AuthStatus _status = AuthStatus.unknown;

  User? _user;

  String? _error;

  AuthStatus get status => _status;

  User? get user => _user;

  bool get isAuthenticated => _status == AuthStatus.authenticated;

  bool get isLoading =>
      _status == AuthStatus.authenticating ||
      _status == AuthStatus.unknown;

  String? get error => _error;

  /// Restore a persisted session. Called once at app start from Splash.
  Future<void> init() async {
    final token = await AppStorage.readToken();
    if (token == null || token.isEmpty) {
      _setStatus(AuthStatus.unauthenticated);
      return;
    }

    _client.token = token;
    _setStatus(AuthStatus.authenticating);

    try {
      final user = await _repository.me();
      _user = user;
      await AppStorage.writeUserJson(user.toJson());
      _setStatus(AuthStatus.authenticated);
    } on ApiException {
      // Token rejected or revoked (e.g. password changed, account
      // deactivated). Discard the stale session.
      await _clearSession();
    }
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    _error = null;
    _setStatus(AuthStatus.authenticating);
    try {
      final result = await _repository.login(
        email: email,
        password: password,
      );
      await _applyAuthResult(result);
    } on ApiException catch (e) {
      _error = e.message;
      _setStatus(AuthStatus.unauthenticated);
      rethrow;
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String passwordConfirmation,
  }) async {
    _error = null;
    _setStatus(AuthStatus.authenticating);
    try {
      final result = await _repository.register(
        name: name,
        email: email,
        phone: phone,
        password: password,
        passwordConfirmation: passwordConfirmation,
      );
      await _applyAuthResult(result);
    } on ApiException catch (e) {
      _error = e.message;
      _setStatus(AuthStatus.unauthenticated);
      rethrow;
    }
  }

  Future<void> logout() async {
    final token = await FcmService.getToken();
    try {
      await _repository.logout();
    } on ApiException {
      // Best effort — the local session is cleared regardless.
    }
    if (token != null && token.isNotEmpty) {
      try {
        await notifications?.unregisterDeviceToken(token);
      } catch (_) {}
    }
    await _clearSession();
  }

  /// Refresh the cached user (e.g. after profile update).
  Future<void> updateUser(User user) async {
    _user = user;
    await AppStorage.writeUserJson(user.toJson());
    notifyListeners();
  }

  /// Called after change-password/deactivate: the backend already revoked
  /// every token, so the app must forget the session too.
  Future<void> forceLogout() => _clearSession();

  Future<void> _applyAuthResult(AuthResult result) async {
    _client.token = result.token;
    _user = result.user;
    await AppStorage.writeSession(
      token: result.token,
      userId: result.user.userId,
      userJson: result.user.toJson(),
    );
    _setStatus(AuthStatus.authenticated);
    // Best-effort: register FCM device token so the backend can push
    // booking/payment notifications. Never blocks the auth flow.
    _registerDeviceToken();
  }

  Future<void> _registerDeviceToken() async {
    final repo = notifications;
    if (repo == null) return;
    final token = await FcmService.init();
    if (token == null || token.isEmpty) return;
    final platform = defaultTargetPlatform == TargetPlatform.iOS
        ? 'ios'
        : 'android';
    try {
      await repo.registerDeviceToken(token: token, platform: platform);
    } catch (_) {
      // ignore — token registration is best-effort
    }
  }

  Future<void> _handleUnauthorized() async {
    if (isAuthenticated) {
      await _clearSession();
    }
  }

  Future<void> _clearSession() async {
    await AppStorage.clear();
    _user = null;
    _client.token = null;
    _setStatus(AuthStatus.unauthenticated);
  }

  void _setStatus(AuthStatus value) {
    _status = value;
    notifyListeners();
  }
}
