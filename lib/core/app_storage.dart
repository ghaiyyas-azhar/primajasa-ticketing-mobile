import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Session storage.
///
/// The Sanctum bearer token lives in [FlutterSecureStorage] (Android
/// Keystore / iOS Keychain) per the security requirement (AUTH-02); the
/// non-sensitive user cache stays in SharedPreferences so the Splash
/// screen can render instantly before the token is validated against
/// `GET /api/auth/me`.
class AppStorage {
  AppStorage._();

  static const _kToken = 'auth_token';

  static const _kUser = 'auth_user';

  static const _kUserId = 'auth_user_id';

  static const FlutterSecureStorage _secure = FlutterSecureStorage();

  static Future<String?> readToken() async {
    final stored = await _secure.read(key: _kToken);
    if (stored != null && stored.isNotEmpty) return stored;

    // One-time migration from the legacy plaintext SharedPreferences
    // token. Removes the plaintext copy after the secure write.
    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString(_kToken);
    if (legacy != null && legacy.isNotEmpty) {
      await _secure.write(key: _kToken, value: legacy);
      await prefs.remove(_kToken);
      return legacy;
    }
    return null;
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
    await _secure.write(key: _kToken, value: token);
    final prefs = await SharedPreferences.getInstance();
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
    await _secure.delete(key: _kToken);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kToken);
    await prefs.remove(_kUserId);
    await prefs.remove(_kUser);
  }
}
