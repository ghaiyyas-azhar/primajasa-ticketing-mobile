import 'package:flutter_test/flutter_test.dart';
import 'package:primajasa_app/core/config.dart';

void main() {
  group('AppConfig.apiBaseUrl', () {
    test('uses platform-based defaults when APP_BACKEND_URL is not set', () {
      // When running tests without --dart-define=APP_BACKEND_URL,
      // _dartDefineOrigin is empty, so platform defaults apply.
      final origin = AppConfig.apiOrigin;

      // Verify it's a valid http URL
      expect(origin.startsWith('http://') || origin.startsWith('https://'),
          isTrue,
          reason: 'apiOrigin must be http/https, got: $origin');

      // Verify /api is appended exactly once
      final baseUrl = AppConfig.apiBaseUrl;
      expect(baseUrl.endsWith('/api'), isTrue,
          reason: 'apiBaseUrl must end with /api, got: $baseUrl');
      expect(baseUrl.contains('/api/api'), isFalse,
          reason: 'apiBaseUrl must not contain /api/api, got: $baseUrl');
    });

    test('apiBaseUrl has exactly one /api suffix', () {
      final baseUrl = AppConfig.apiBaseUrl;
      final apiCount = '/api'.allMatches(baseUrl).length;
      expect(apiCount, 1,
          reason: 'Expected exactly one /api in baseUrl, got: $baseUrl');
    });

    test('apiOrigin has no trailing slash', () {
      final origin = AppConfig.apiOrigin;
      expect(origin.endsWith('/'), isFalse,
          reason: 'apiOrigin must not end with slash, got: $origin');
    });
  });

  group('AppConfig._normalizeOrigin', () {
    // Test the normalization logic indirectly through storageUrl behavior
    // since _normalizeOrigin is private. We verify that apiBaseUrl
    // correctly normalizes by checking the final output.

    test('apiBaseUrl handles origin with trailing slash correctly', () {
      // The implementation strips trailing slash before appending /api.
      // We verify this by checking the final apiBaseUrl format.
      final baseUrl = AppConfig.apiBaseUrl;
      expect(baseUrl.endsWith('/api'), isTrue);
      expect(!baseUrl.endsWith('//api'), isTrue,
          reason: 'Must not have double slash before /api');
    });

    test('storageUrl passes through absolute URLs unchanged', () {
      expect(
        AppConfig.storageUrl('https://example.com/file.jpg'),
        'https://example.com/file.jpg',
      );
      expect(
        AppConfig.storageUrl('http://example.com/file.jpg'),
        'http://example.com/file.jpg',
      );
      expect(
        AppConfig.storageUrl('data:image/png;base64,abc'),
        'data:image/png;base64,abc',
      );
    });

    test('storageUrl handles relative paths', () {
      final url = AppConfig.storageUrl('avatars/test.jpg');
      expect(url.contains('/storage/avatars/test.jpg'), isTrue,
          reason: 'storageUrl should include /storage/, got: $url');
    });

    test('storageUrl handles leading slash', () {
      final url = AppConfig.storageUrl('/avatars/test.jpg');
      expect(url.contains('/storage/avatars/test.jpg'), isTrue,
          reason: 'storageUrl should normalize leading slash, got: $url');
    });

    test('storageUrl returns empty for empty input', () {
      expect(AppConfig.storageUrl(''), '');
    });
  });

  group('AppConfig Midtrans', () {
    test('defaults to sandbox host', () {
      expect(AppConfig.midtransSnapHost,
          AppConfig.midtransSnapSandboxHost);
    });

    test('snapUrl constructs valid URL', () {
      final url = AppConfig.snapUrl('test-token');
      expect(url, contains('test-token'));
      expect(url.startsWith('https://'), isTrue);
    });
  });
}
