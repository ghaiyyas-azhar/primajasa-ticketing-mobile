import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Background handler — must be top-level function.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

/// Firebase Cloud Messaging wiring (Fase 3).
///
/// Real push delivery requires the Firebase project files
/// (`android/app/google-services.json` and
/// `ios/Runner/GoogleService-Info.plist`) plus the google-services
/// Gradle plugin (see android/settings.gradle.kts + build.gradle.kts).
/// Until those are in place, [init] is a no-op that never throws.
class FcmService {
  FcmService._();

  static bool _initialized = false;

  static Future<String?> init() async {
    if (_initialized) return null;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
      final token = await _registerAndWait(messaging);
      _initialized = true;
      return token;
    } catch (e) {
      debugPrint('FCM init skipped: $e');
      return null;
    }
  }

  static Future<String?> getToken() async {
    try {
      return await _registerAndWait(FirebaseMessaging.instance);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _registerAndWait(FirebaseMessaging messaging) async {
    final completer = Completer<String?>();
    final sub = messaging.onRegistered.listen(
      (token) => completer.complete(token),
    );
    await messaging.register();
    final token = await completer.future.timeout(
      const Duration(seconds: 10),
      onTimeout: () => null,
    );
    await sub.cancel();
    return token;
  }
}
