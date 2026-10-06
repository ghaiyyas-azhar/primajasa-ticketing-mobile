import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// App-level configuration.
///
/// The Laravel backend is served from `APP_URL` in the project `.env`
/// (default `http://localhost:8000`). Per-platform resolution is required
/// because the Android emulator reaches the host machine via `10.0.2.2`
/// while desktop/iOS simulators use `localhost`.
class AppConfig {
  AppConfig._();

  /// Backend origin. Override here when testing against a LAN URL so
  /// physical devices can reach the API, e.g. `http://192.168.1.10:8000`.
  /// A loopback value also works over USB via `adb reverse tcp:8000 tcp:8000`
  /// (independent of Wi-Fi subnet and firewall rules).
  static const String _apiOriginOverride = 'http://192.168.1.105:8000';
  static const int _port = 8000;

  static const String localhostOrigin = 'http://localhost:$_port';

  static const String emulatorOrigin = 'http://10.0.2.2:$_port';
  static String get apiOrigin =>
      _apiOriginOverride.isNotEmpty
          ? _apiOriginOverride
          : (kIsWeb ? localhostOrigin : _defaultOrigin);

  static String get _defaultOrigin {
    if (Platform.isAndroid) return emulatorOrigin;
    return localhostOrigin;
  }

  static String get apiBaseUrl => '$apiOrigin/api';

  /// Absolute URL for a file on Laravel's `public` disk.
  ///
  /// Uploads (`avatar`, `foto_bus`) are stored via `->store($folder, 'public')`,
  /// so the API returns a disk-relative path such as `avatars/x.jpg` while the
  /// file is actually served from `/storage/avatars/x.jpg` (requires
  /// `php artisan storage:link`). Values that are already absolute URLs or
  /// `data:` URIs are passed through untouched.
  static String storageUrl(String path) {
    if (path.isEmpty) return path;
    if (path.startsWith('http://') ||
        path.startsWith('https://') ||
        path.startsWith('data:')) {
      return path;
    }
    final normalized = path.startsWith('/') ? path.substring(1) : path;
    if (normalized.startsWith('storage/')) return '$apiOrigin/$normalized';
    return '$apiOrigin/storage/$normalized';
  }

  /// Midtrans Snap virtual-account redirect host (sandbox).
  ///
  /// Switches to the production host when `MIDTRANS_IS_PRODUCTION=true` on
  /// the backend. The host only changes the webview URL; the Snap token
  /// itself is always issued by the backend's `POST /payments/{booking}`.
  static const String midtransSnapSandboxHost =
      'https://app.sandbox.midtrans.com/snap/v2/vtweb';

  static const String midtransSnapProductionHost =
      'https://app.midtrans.com/snap/v2/vtweb';

  /// Whether the backend is configured for Midtrans production.
  ///
  /// Mirrors `MIDTRANS_IS_PRODUCTION` from `config/midtrans.php`. This flag
  /// is used to pick the Snap host for the in-app payment webview.
  static const bool midtransIsProduction = false;

  static String get midtransSnapHost => midtransIsProduction
      ? midtransSnapProductionHost
      : midtransSnapSandboxHost;

  static String snapUrl(String snapToken) =>
      '$midtransSnapHost/$snapToken';
}
