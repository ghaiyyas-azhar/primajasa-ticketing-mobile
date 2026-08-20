import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Simple persisted session storage backed by SharedPreferences.
///
/// Stores the Sanctum bearer token plus a cached copy of the authenticated
/// user so the Splash screen can restore the session without a network call
/// (the token is still validated against `GET /api/auth/me`).
class AppStorage {
  AppStorage._();

  static const _kToken = 'auth_token';

  static const _kUser = 'auth_user';

  static const _kUserId = 'auth_user_id';

  static Future<String?> readToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kToken);
  }

  static Future<int?> readUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kUserId);
  }

  static Future<Map<String, dynamic>?> readUserJson() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kUser);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> writeSession({
    required String token,
    required int userId,
    Map<String, dynamic>? userJson,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kToken, token);
    await prefs.setInt(_kUserId, userId);
    if (userJson != null) {
      await prefs.setString(_kUser, jsonEncode(userJson));
    }
  }

  static Future<void> writeUserJson(Map<String, dynamic> userJson) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kUser, jsonEncode(userJson));
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kToken);
    await prefs.remove(_kUserId);
    await prefs.remove(_kUser);
  }
}
