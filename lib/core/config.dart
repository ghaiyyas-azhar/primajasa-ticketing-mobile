import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// App-level configuration.
///
/// Backend origin is resolved in this order:
/// 1. `APP_BACKEND_URL` from `--dart-define` (recommended for production/staging)
/// 2. Platform-based defaults for local development:
///    - Android emulator: `http://10.0.2.2:8000`
///    - Web/desktop/iOS: `http://localhost:8000`
class AppConfig {
  AppConfig._();

  /// Backend origin supplied via `--dart-define=APP_BACKEND_URL=...`.
  /// Empty string means "use platform-based defaults".
  static const String _dartDefineOrigin =
      String.fromEnvironment('APP_BACKEND_URL', defaultValue: '');

  static const int _port = 8000;

  static const String localhostOrigin = 'http://localhost:$_port';

  static const String emulatorOrigin = 'http://10.0.2.2:$_port';

  /// Resolves the backend origin. Returns a validated, normalized URL.
  ///
  /// Throws [ArgumentError] if `_dartDefineOrigin` is non-empty but not a
  /// valid `http://` or `https://` URL.
  static String get apiOrigin {
    if (_dartDefineOrigin.isNotEmpty) {
      return _normalizeOrigin(_dartDefineOrigin);
    }
    if (kIsWeb) return localhostOrigin;
    return _defaultOrigin;
  }

  static String get _defaultOrigin {
    if (Platform.isAndroid) return emulatorOrigin;
    return localhostOrigin;
  }

  /// Full API base URL including the `/api` path segment.
  /// Ensures `/api` is appended exactly once regardless of trailing slash.
  static String get apiBaseUrl => '${_stripTrailingSlash(apiOrigin)}/api';

  /// Normalizes an origin URL: validates scheme, strips trailing slash.
  static String _normalizeOrigin(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('APP_BACKEND_URL must not be empty.');
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasAuthority || uri.scheme.isEmpty) {
      throw ArgumentError(
        'APP_BACKEND_URL must be a valid http:// or https:// URL, '
        'got: $trimmed',
      );
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw ArgumentError(
        'APP_BACKEND_URL scheme must be http or https, '
        'got: ${uri.scheme}',
      );
    }
    // Strip trailing slash to avoid double-slash when appending /api.
    return _stripTrailingSlash(uri.origin);
  }

  static String _stripTrailingSlash(String url) {
    var result = url;
    while (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    return result;
  }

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
  /// Can be overridden via `--dart-define=APP_MIDTRANS_PRODUCTION=true`.
  /// Defaults to sandbox (false) for local development.
  static const bool midtransIsProduction = bool.fromEnvironment(
    'APP_MIDTRANS_PRODUCTION',
    defaultValue: false,
  );

  static String get midtransSnapHost => midtransIsProduction
      ? midtransSnapProductionHost
      : midtransSnapSandboxHost;

  static String snapUrl(String snapToken) =>
      '$midtransSnapHost/$snapToken';
}
