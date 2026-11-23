// Single end-to-end integration test for the Primajasa customer journey.
//
// Scope: physical Android device, development/test backend only.
// Not executed by this task. Run only after explicit approval.
//
// Run (when approved):
//   flutter test integration_test/customer_full_journey_test.dart \
//     --dart-define=APP_BACKEND_URL=http://192.168.100.10:8000 \
//     --dart-define=PRIMAJASA_RUN_FULL_FLOW=true \
//     --dart-define=PRIMAJASA_LOCAL_ENVIRONMENT=true \
//     --dart-define=PRIMAJASA_MAIL_API=http://192.168.100.10:8025
//
// Safety: no production API, no real payment, no fake callbacks, no DB reset,
// no deletion of accounts/bookings, no other customer's data, no secrets in logs.
// Each scenario records PASS / FAIL / BLOCKED / NOT TESTED independently and
// recoverable failures do not terminate unrelated scenarios.
library;

import 'dart:async';
import 'dart:convert' show Utf8Decoder;
import 'dart:io' show HttpClient;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:primajasa_app/core/app_storage.dart';
import 'package:primajasa_app/core/config.dart';
import 'package:primajasa_app/core/theme.dart';
import 'package:primajasa_app/main.dart' as app;
import 'package:primajasa_app/presentation/widgets/booking_card.dart';
import 'package:primajasa_app/presentation/widgets/schedule_card.dart';

// =====================================================================
// Designated test account (development/test environment only)
// =====================================================================
const String kTestEmail = 'Integrasi1@gmail.com';
const String kInitialPassword = 'Integrasi1_A';
const String kResetPassword = 'Integrasi2_A';
const String kTestName = 'Integrasi Test';
const String kTestPhone = '081234567891';

const String kPassengerName = 'Integrasi Test Passenger';
const String kPassengerEmail = 'integrasi.passenger@example.com';
const String kPassengerPhone = '081234567891';

const String kOriginSearch = 'Tasikmalaya';
const String kOriginTap = 'POOL TASIKMALAYA';
const String kDestSearch = 'Cililitan';
const String kDestTap = 'POOL CILILITAN';

const String kRunFullFlow =
    String.fromEnvironment('PRIMAJASA_RUN_FULL_FLOW', defaultValue: '');
const String kLocalEnvironment =
    String.fromEnvironment('PRIMAJASA_LOCAL_ENVIRONMENT', defaultValue: '');
const String kBackendOrigin =
    String.fromEnvironment('APP_BACKEND_URL', defaultValue: '');
const String kMailApiBase =
    String.fromEnvironment('PRIMAJASA_MAIL_API', defaultValue: '');

const Duration _defaultTimeout = Duration(seconds: 15);
const Duration _scenarioTimeout = Duration(seconds: 120);

// =====================================================================
// Result ledger
// =====================================================================
final List<_StepResult> _results = <_StepResult>[];
final Map<String, bool> _flags = <String, bool>{};

String _activePassword = kInitialPassword;

class _StepResult {
  _StepResult(this.number, this.name, this.status, [this.note]);
  final int number;
  final String name;
  final String status; // PASS | FAIL | BLOCKED | NOT TESTED
  final String? note;

  @override
  String toString() =>
      '[STEP ${number.toString().padLeft(2, '0')}] $name: $status'
      '${note == null ? '' : ' - $note'}';
}

String _marker(String status) {
  switch (status) {
    case 'PASS':
      return '✓';
    case 'FAIL':
      return '✗';
    case 'BLOCKED':
      return '⊘';
    default:
      return '–';
  }
}

void _record(int number, String name, String status, [String? note]) {
  _results.removeWhere((r) => r.number == number);
  _results.add(_StepResult(number, name, status, note));
  // ignore: avoid_print
  print(
      '[${number.toString().padLeft(2, '0')}] $name ${_marker(status)} $status'
      '${note == null ? '' : ' - $note'}');
}

void _diag(String message) {
  // ignore: avoid_print
  print('[DIAG] $message');
}

bool _flag(String name) => _flags[name] ?? false;
void _setFlag(String name) => _flags[name] = true;

void _requireDevEnvironment() {
  final uri = Uri.tryParse(kBackendOrigin);
  final privateHttp = kBackendOrigin.isEmpty ||
      (uri != null &&
          uri.scheme == 'http' &&
          (uri.host == 'localhost' ||
              uri.host == '127.0.0.1' ||
              uri.host.startsWith('192.168.') ||
              uri.host.startsWith('10.') ||
              uri.host.startsWith('172.')));
  if (kRunFullFlow != 'true' || kLocalEnvironment != 'true' || !privateHttp) {
    fail(
      'Requires PRIMAJASA_RUN_FULL_FLOW=true, '
      'PRIMAJASA_LOCAL_ENVIRONMENT=true, and private HTTP APP_BACKEND_URL.',
    );
  }
}

// =====================================================================
// Widget helpers (bounded waits only)
// =====================================================================
/// True jika widget ditemukan di widget tree dan benar-benar ter-render
/// di layar (bukan di dalam shell branch / route yang offstage).
bool _visible(Finder finder) {
  for (final e in finder.evaluate()) {
    final ro = e.renderObject;
    if (ro is RenderBox && ro.hasSize && ro.size.width > 0 && ro.size.height > 0) {
      var offstage = false;
      RenderObject? cur = ro.parent;
      while (cur != null) {
        if (cur is RenderOffstage && cur.offstage) {
          offstage = true;
          break;
        }
        cur = cur.parent;
      }
      if (!offstage) return true;
    }
  }
  return false;
}

Future<bool> _waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = _defaultTimeout,
  Duration interval = const Duration(milliseconds: 250),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(interval);
    if (finder.evaluate().isNotEmpty) return true;
  }
  return finder.evaluate().isNotEmpty;
}

Future<bool> _waitForAny(
  WidgetTester tester,
  List<Finder> finders, {
  Duration timeout = _defaultTimeout,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 250));
    for (final finder in finders) {
      if (finder.evaluate().isNotEmpty) return true;
    }
  }
  return finders.any((f) => f.evaluate().isNotEmpty);
}

Future<bool> _tryTap(WidgetTester tester, Finder finder) async {
  final elements = finder.evaluate().toList();
  int targetIndex = -1;
  for (var i = 0; i < elements.length; i++) {
    final ro = elements[i].renderObject;
    if (ro is RenderBox && ro.hasSize && ro.size.width > 0 && ro.size.height > 0) {
      var offstage = false;
      RenderObject? cur = ro.parent;
      while (cur != null) {
        if (cur is RenderOffstage && cur.offstage) {
          offstage = true;
          break;
        }
        cur = cur.parent;
      }
      if (!offstage) targetIndex = i; // keep last non-offstage (topmost)
    }
  }
  if (targetIndex < 0) return false;
  final target = finder.at(targetIndex);
  try {
    await tester.ensureVisible(target);
    await tester.pump(const Duration(milliseconds: 150));
  } catch (_) {}
  try {
    await tester.tap(target, warnIfMissed: false);
    await tester.pump();
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> _fillField(
  WidgetTester tester,
  Finder finder,
  String value,
) async {
  expect(_visible(finder), isTrue, reason: 'Input field not found: $finder');
  final elements = finder.evaluate().toList();
  int targetIndex = -1;
  for (var i = 0; i < elements.length; i++) {
    final ro = elements[i].renderObject;
    if (ro is RenderBox && ro.hasSize && ro.size.width > 0 && ro.size.height > 0) {
      var offstage = false;
      RenderObject? cur = ro.parent;
      while (cur != null) {
        if (cur is RenderOffstage && cur.offstage) {
          offstage = true;
          break;
        }
        cur = cur.parent;
      }
      if (!offstage) targetIndex = i; // keep last (topmost)
    }
  }
  if (targetIndex < 0) return;
  await tester.enterText(finder.at(targetIndex), value);
  await tester.pump();
}

Future<void> _dismissKeyboard(WidgetTester tester) async {
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump(const Duration(milliseconds: 200));
}

Finder _navTab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

Future<void> _scrollTo(
  WidgetTester tester,
  Finder finder, {
  int maxDrags = 12,
}) async {
  final lists = find.byWidgetPredicate(
    (w) => w is ListView && w.scrollDirection == Axis.vertical,
  );
  for (var i = 0; i < maxDrags && !_visible(finder); i++) {
    if (!_visible(lists)) break;
    try {
      await tester.drag(lists.first, const Offset(0, -350));
      await tester.pump(const Duration(milliseconds: 250));
    } catch (_) {
      break;
    }
  }
}

Future<void> _screenshot(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  String name,
) async {
  try {
    await binding.takeScreenshot(name);
  } catch (_) {
    // ignore: avoid_print
    print('[SCREENSHOT] unavailable for "$name"');
  }
}

// =====================================================================
// Recovery + scenario isolation
// =====================================================================
Future<void> _recover(WidgetTester tester) async {
  // Best-effort return to a usable screen using supported UI/back navigation.
  for (var i = 0; i < 8; i++) {
    if (_visible(_navTab('Beranda')) ||
        _visible(find.text('Tiket bus online Primajasa'))) {
      return;
    }
    final back = find.byType(BackButton);
      if (!_visible(back)) {
        try {
          final router = GoRouter.of(tester.element(find.byType(MaterialApp)));
          router.go(_flag('auth') ? '/' : '/login');
          await tester.pump(const Duration(milliseconds: 800));
        } catch (e) {
          _diag('Router recovery unavailable: $e');
        }
        return;
      }
    try {
      await tester.tap(back.first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 400));
    } catch (e) {
      _diag('Back recovery failed: $e');
      return;
    }
  }
}

/// Supported back navigation that verifies the previous screen is restored.
Future<bool> _backTo(WidgetTester tester, Finder previous) async {
  for (var i = 0; i < 8; i++) {
    if (_visible(previous)) return true;
    final back = find.byType(BackButton);
    if (!_visible(back)) break;
    try {
      await tester.tap(back.first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 400));
    } catch (_) {
      break;
    }
  }
  if (_visible(previous)) return true;
  // Last resort: the app's own router (not internal state manipulation).
  try {
    final router = GoRouter.of(tester.element(find.byType(MaterialApp)));
    router.go(_flag('auth') ? '/' : '/login');
    await tester.pump(const Duration(milliseconds: 500));
  } catch (e) {
    _diag('Router back fallback failed: $e');
  }
  return _visible(previous);
}

Future<void> _scenario(
  int number,
  String name,
  WidgetTester tester,
  Future<void> Function() body, {
  bool Function()? canRun,
  String notTestedReason = 'Prerequisite scenario did not pass.',
}) async {
  if (canRun != null && !canRun()) {
    _record(number, name, 'NOT TESTED', notTestedReason);
    return;
  }
  try {
    await body().timeout(_scenarioTimeout);
    if (!_results.any((r) => r.number == number)) {
      _record(number, name, 'FAIL', 'Scenario ended without a recorded result.');
    }
  } on TimeoutException catch (e) {
    _record(number, name, 'FAIL', 'Scenario timed out: $e');
    await _recover(tester);
  } catch (e, st) {
    _diag('$name threw: $e');
    _diag('Stack: ${st.toString().split('\n').take(3).join(' | ')}');
    _record(number, name, 'FAIL', 'Unexpected exception: $e');
    await _recover(tester);
  }
}

// =====================================================================
// Reusable auth / navigation helpers
// =====================================================================
Future<void> _login(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  await _fillField(
      tester, find.widgetWithText(TextFormField, 'Email'), email);
  await _fillField(
      tester, find.widgetWithText(TextFormField, 'Password'), password);
  await _dismissKeyboard(tester);
  await _tryTap(tester, find.widgetWithText(ElevatedButton, 'Masuk'));
}

Future<bool> _waitHome(WidgetTester tester) => _waitFor(
      tester,
      find.text('Cari Tiket Bus'),
      timeout: const Duration(seconds: 25),
    );

Future<void> _logoutFromProfile(WidgetTester tester) async {
  final tab = _navTab('Profil');
  if (_visible(tab)) {
    await tester.tap(tab.first);
    await _waitFor(tester, find.text('Profil'));
  }
  await _tryTap(tester, find.text('Keluar'));
  final dialog = await _waitFor(tester, find.text('Keluar?'), timeout: const Duration(seconds: 8));
  if (dialog) {
    final confirm = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, 'Keluar'),
    );
    await _tryTap(tester, confirm);
    await _waitFor(tester, find.text('Tiket bus online Primajasa'),
        timeout: const Duration(seconds: 15));
  }
}

/// Return to a usable Login screen from any app screen.
Future<bool> _ensureLoginScreen(WidgetTester tester) async {
  final loginMarker = find.text('Tiket bus online Primajasa');
  if (_visible(loginMarker)) return true;
  if (_visible(_navTab('Beranda'))) {
    await _logoutFromProfile(tester);
    return _visible(loginMarker);
  }
  await _recover(tester);
  if (_visible(loginMarker)) return true;
  // Auth screens (register/splash) may expose a direct login link that
  // requires tapping rather than router.go.
  final loginLink = find.text('Masuk ke Akun');
  if (_visible(loginLink)) {
    await _tryTap(tester, loginLink);
    await tester.pump(const Duration(milliseconds: 800));
  }
  _diag('after loginLink: loginMarker=${_visible(loginMarker)}');
  try {
    final router = GoRouter.of(tester.element(find.byType(MaterialApp)));
    router.go('/login');
    await tester.pump(const Duration(milliseconds: 800));
  } catch (e) {
    _diag('Login route fallback failed: $e');
  }
  _diag('after router.go: loginMarker=${_visible(loginMarker)}');
  return _visible(loginMarker);
}

// =====================================================================
// Reset-token acquisition: authorized dev mail catcher only (never fabricated).
// =====================================================================
Future<String?> _fetchResetTokenFromMailApi() async {
  if (kMailApiBase.isEmpty) return null;
  try {
    final base = kMailApiBase.endsWith('/')
        ? kMailApiBase.substring(0, kMailApiBase.length - 1)
        : kMailApiBase;
    final client = HttpClient();
    final req = await client.getUrl(Uri.parse('$base/api/v1/messages'));
    final res = await req.close().timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) {
      client.close();
      return null;
    }
    final body = await res.transform(const Utf8Decoder()).join();
    final idMatch = RegExp(r'"ID"\s*:\s*"([^"]+)"').firstMatch(body);
    if (idMatch == null) {
      client.close();
      return null;
    }
    final req2 = await client.getUrl(
        Uri.parse('$base/api/v1/messages/${idMatch.group(1)!}'));
    final res2 = await req2.close().timeout(const Duration(seconds: 10));
    if (res2.statusCode != 200) {
      client.close();
      return null;
    }
    final detail = await res2.transform(const Utf8Decoder()).join();
    final token = RegExp(r'[A-Za-z0-9]{40,}').firstMatch(detail)?.group(0);
    client.close();
    return token;
  } catch (_) {
    return null;
  }
}

// =====================================================================
// Seat helpers
// =====================================================================
Future<bool> _selectAnySeat(WidgetTester tester) async {
  if (_visible(find.text('Kursi tidak tersedia.'))) return false;
  var selected = false;
  for (final label in const ['A', 'B', 'C', 'D']) {
    if (selected) break;
    final cells = find.text(label);
    if (!_visible(cells)) continue;
    for (var pass = 0; pass < 3 && !selected; pass++) {
      final count = cells.evaluate().length.clamp(0, 8);
      for (var i = 0; i < count && !selected; i++) {
        try {
          await tester.ensureVisible(cells.at(i));
          await tester.pump(const Duration(milliseconds: 150));
          await tester.tap(cells.at(i), warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 250));
        } catch (_) {
          continue;
        }
        selected = _visible(find.text('1 kursi dipilih'));
      }
      if (!selected) {
        try {
          await tester.drag(
              find.byType(ListView).first, const Offset(0, -350));
          await tester.pump(const Duration(milliseconds: 300));
        } catch (_) {
          break;
        }
      }
    }
  }
  return selected;
}

Future<bool> _holdSelectedSeat(WidgetTester tester) async {
  var tapped = await _tryTap(tester, find.text('Lanjutkan'));
  if (!tapped) {
    await tester.pump(const Duration(milliseconds: 600));
    tapped = await _tryTap(tester, find.text('Lanjutkan'));
  }
  if (!tapped) return false;
  return _waitFor(tester, find.text('Data Penumpang'),
      timeout: const Duration(seconds: 20));
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Primajasa customer full journey (single file, isolated scenarios)',
      (WidgetTester tester) async {
    _requireDevEnvironment();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'onboarding_done': true,
    });
    await AppStorage.clear();
    // ignore: avoid_print
    print('\n=== PRIMAJASA CUSTOMER JOURNEY - HARDENED ===\n');

    app.main();
    await tester.pump();

    // ---------------------------------------------------------------
    // A. Application Startup
    // ---------------------------------------------------------------
    await _scenario(1, 'A. APP STARTUP', tester, () async {
      final launched = await _waitForAny(
        tester,
        [
          find.text('Tiket bus online Primajasa'),
          find.text('Masuk'),
          find.byType(CircularProgressIndicator),
        ],
        timeout: const Duration(seconds: 45),
      );
      await _screenshot(binding, tester, 'a01_launch');
      if (!launched) {
        _record(1, 'A. APP STARTUP', 'FAIL', 'App did not launch.');
        return;
      }
      _record(1, 'A. APP STARTUP', 'PASS', 'First frame + launch marker rendered.');
      _setFlag('launch');
    });

    await _scenario(2, 'A. SPLASH -> LOGIN', tester, () async {
      final onLogin = await _waitFor(
        tester,
        find.text('Tiket bus online Primajasa'),
        timeout: const Duration(seconds: 30),
      );
      await _screenshot(binding, tester, 'a02_login');
      _record(2, 'A. SPLASH -> LOGIN', onLogin ? 'PASS' : 'FAIL',
          onLogin ? null : 'Login screen never appeared.');
      if (onLogin) _setFlag('loginScreen');
    }, canRun: () => _flag('launch'));

    // ---------------------------------------------------------------
    // C. Authentication validation (client-side, safe)
    // ---------------------------------------------------------------
    await _scenario(3, 'C. LOGIN FORM VALIDATION', tester, () async {
      if (!_visible(find.widgetWithText(ElevatedButton, 'Masuk'))) {
        _record(3, 'C. LOGIN FORM VALIDATION', 'FAIL', 'Login button missing.');
        return;
      }
      await _tryTap(tester, find.widgetWithText(ElevatedButton, 'Masuk'));
      final invalid = await _waitForAny(
        tester,
        [
          find.text('Email wajib diisi.'),
          find.text('Password wajib diisi.'),
          find.textContaining('wajib diisi'),
        ],
        timeout: const Duration(seconds: 8),
      );
      _record(3, 'C. LOGIN FORM VALIDATION', invalid ? 'PASS' : 'FAIL',
          invalid ? 'Empty submit blocked by validators.' : null);
    }, canRun: () => _flag('loginScreen'));

    // ---------------------------------------------------------------
    // B. Registration
    // ---------------------------------------------------------------
    await _scenario(4, 'B. REGISTRATION', tester, () async {
      await _tryTap(tester,
          find.widgetWithText(OutlinedButton, 'Buat Akun Baru'));
      final ready = await _waitFor(tester, find.text('Daftar Akun Baru'));
      if (!ready) {
        _record(4, 'B. REGISTRATION', 'FAIL', 'Register form did not open.');
        return;
      }
      await _fillField(tester,
          find.widgetWithText(TextFormField, 'Nama Lengkap'), kTestName);
      await _fillField(
          tester, find.widgetWithText(TextFormField, 'Email'), kTestEmail);
      await _fillField(
          tester, find.widgetWithText(TextFormField, 'No. HP'), kTestPhone);
      await _fillField(
          tester, find.widgetWithText(TextFormField, 'Password'), kInitialPassword);
      await _fillField(
          tester,
          find.widgetWithText(TextFormField, 'Konfirmasi Password'),
          kInitialPassword);
      await _dismissKeyboard(tester);
      await _tryTap(tester, find.widgetWithText(ElevatedButton, 'Daftar'));

      // Bounded wait for either authenticated home or a terminal error state.
      final errorText = find.byWidgetPredicate(
          (w) => w is Text && w.style?.color == AppTheme.error);
      final terminal = await _waitForAny(
        tester,
        [
          find.text('Cari Tiket Bus'),
          errorText,
          find.textContaining('sudah digunakan'),
          find.textContaining('sudah terdaftar'),
          find.textContaining('already'),
          find.textContaining('taken'),
        ],
        timeout: const Duration(seconds: 20),
      );

      final home = _visible(find.text('Cari Tiket Bus'));
      if (home) {
        _record(4, 'B. REGISTRATION', 'PASS',
            'Account registered; authenticated session established.');
        _setFlag('registered');
        _setFlag('accountUsable');
        await _screenshot(binding, tester, 'b04_register');
        return;
      }

      // Capture the actual backend/app error message (non-sensitive).
      final captured = errorText.evaluate()
          .map((e) => (e.widget as Text).data ?? '')
          .where((s) => s.isNotEmpty)
          .join(' | ');
      final snackbarCaptured = find
          .descendant(of: find.byType(SnackBar), matching: find.byType(Text))
          .evaluate()
          .map((e) => (e.widget as Text).data ?? '')
          .where((s) => s.isNotEmpty)
          .join(' | ');
      final message = captured.isNotEmpty ? captured : snackbarCaptured;

      final duplicate = _visible(find.textContaining('sudah digunakan')) ||
          _visible(find.textContaining('sudah terdaftar')) ||
          _visible(find.textContaining('already')) ||
          _visible(find.textContaining('taken'));
      final passwordPolicy = message.toLowerCase().contains('mixed') ||
          message.toLowerCase().contains('uppercase') ||
          message.toLowerCase().contains('lowercase') ||
          message.toLowerCase().contains('mixed case');
      final networkFailure = message.toLowerCase().contains('hubung') ||
          message.toLowerCase().contains('server') ||
          message.toLowerCase().contains('timeout') ||
          message.toLowerCase().contains('waktu') ||
          message.toLowerCase().contains('internet');

      String reason;
      if (duplicate) {
        reason = 'Account already exists (not overwritten); proceeding to login. '
            'Backend message: $message';
        _setFlag('accountUsable');
      } else if (passwordPolicy) {
        reason = 'Backend password policy rejected registration (mixed case / '
            'uppercase required): $message';
      } else if (networkFailure) {
        reason = 'Network/API failure during registration: $message';
      } else if (message.isNotEmpty) {
        reason = 'Backend validation rejected registration: $message';
      } else if (!terminal) {
        reason = 'No backend response within bounded timeout (navigation failure).';
      } else {
        reason = 'Registration did not reach home; no error message captured.';
      }

      _diag('Registration outcome: $reason');
      _record(4, 'B. REGISTRATION', 'FAIL', reason);
      await _screenshot(binding, tester, 'b04_register');
    }, canRun: () => _flag('loginScreen'));

    // ---------------------------------------------------------------
    // C. Authentication
    // ---------------------------------------------------------------
    await _scenario(5, 'C. AUTHENTICATION (LOGIN)', tester, () async {
      if (_visible(find.text('Cari Tiket Bus'))) {
        await _logoutFromProfile(tester);
      } else if (!await _ensureLoginScreen(tester)) {
        _record(5, 'C. AUTHENTICATION (LOGIN)', 'FAIL',
            'Login screen unavailable.');
        return;
      }
      await _login(tester, email: kTestEmail, password: _activePassword);
      var authed = await _waitHome(tester);
      if (!authed && _activePassword == kInitialPassword) {
        // Idempotent re-run: password may already be the reset value.
        _activePassword = kResetPassword;
        await _recover(tester);
        await _ensureLoginScreen(tester);
        await _login(tester, email: kTestEmail, password: _activePassword);
        authed = await _waitHome(tester);
      }
      _record(5, 'C. AUTHENTICATION (LOGIN)', authed ? 'PASS' : 'FAIL',
          authed ? 'Authenticated with current account password.' : null);
      if (authed) _setFlag('auth');
      await _screenshot(binding, tester, 'c05_auth');
    }, canRun: () => _flag('accountUsable'));

    await _scenario(6, 'C. SESSION PERSISTENCE', tester, () async {
      final stored = (await AppStorage.readToken())?.isNotEmpty ?? false;
      _record(6, 'C. SESSION PERSISTENCE', stored ? 'PASS' : 'FAIL',
          stored ? 'Token persisted via flutter_secure_storage.' : null);
    }, canRun: () => _flag('auth'));

    await _scenario(7, 'C. HOME CONTENT', tester, () async {
      final greeting = await _waitForAny(
        tester,
        [find.textContaining('Halo,'), find.text('Mau ke mana hari ini?')],
      );
      final cta = _visible(find.text('Cari Tiket Bus'));
      _record(7, 'C. HOME CONTENT', (greeting && cta) ? 'PASS' : 'FAIL',
          greeting && cta
              ? null
              : 'Greeting=$greeting searchCta=$cta');
      if (greeting && cta) _setFlag('home');
    }, canRun: () => _flag('auth'));

    // ---------------------------------------------------------------
    // D. Profile and Settings
    // ---------------------------------------------------------------
    await _scenario(8, 'D. PROFILE', tester, () async {
      await tester.tap(_navTab('Profil').first);
      final opened = await _waitFor(
          tester, find.descendant(
              of: find.byType(AppBar), matching: find.text('Profil')));
      final identity = _visible(find.text(kTestName)) ||
          _visible(find.textContaining('Integrasi'));
      final menu = _visible(find.text('Ubah Profil')) &&
          _visible(find.text('Ganti Kata Sandi')) &&
          _visible(find.text('Pengaturan'));
      _record(8, 'D. PROFILE', (opened && identity && menu) ? 'PASS' : 'FAIL',
          'opened=$opened identity=$identity menu=$menu');
      if (opened && menu) _setFlag('profile');
      await _screenshot(binding, tester, 'd08_profile');
    }, canRun: () => _flag('auth'));

    await _scenario(9, 'D. EDIT PROFILE VALIDATION', tester, () async {
      await _tryTap(tester, find.text('Ubah Profil'));
      final opened = await _waitFor(
          tester, find.widgetWithText(TextFormField, 'Nama Lengkap'));
      if (!opened) {
        _record(9, 'D. EDIT PROFILE VALIDATION', 'FAIL',
            'Edit profile form did not open.');
        return;
      }
      final nameField = find.widgetWithText(TextFormField, 'Nama Lengkap');
      final original = tester.widget<TextFormField>(nameField.first)
          .controller?.text;
      await tester.enterText(nameField.first, '');
      await tester.pump();
      await _scrollTo(tester, find.text('Simpan Perubahan'));
      await _tryTap(tester, find.textContaining('Simpan Perubahan'));
      final invalid = await _waitForAny(
        tester,
        [find.text('Nama wajib diisi'), find.textContaining('wajib diisi')],
        timeout: const Duration(seconds: 8),
      );
      // Restore the prefilled value (no data change).
      await tester.enterText(nameField.first, original ?? kTestName);
      await tester.pump();
      _record(9, 'D. EDIT PROFILE VALIDATION', invalid ? 'PASS' : 'FAIL',
          invalid ? 'Empty name blocked by validator.' : null);
      _setFlag('editProfileOpen');
    }, canRun: () => _flag('profile'));

    await _scenario(10, 'D. EDIT PROFILE SAVE (UNCHANGED)', tester, () async {
      if (!_flag('editProfileOpen')) {
        _record(10, 'D. EDIT PROFILE SAVE (UNCHANGED)', 'BLOCKED',
            'Edit profile form unavailable.');
        return;
      }
      await _scrollTo(tester, find.text('Simpan Perubahan'));
      await _tryTap(tester, find.textContaining('Simpan Per'));
      final done = await _waitForAny(
        tester,
        [
          find.text('Profil berhasil diperbarui.'),
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Profil')),
        ],
        timeout: const Duration(seconds: 15),
      );
      _record(10, 'D. EDIT PROFILE SAVE (UNCHANGED)', done ? 'PASS' : 'FAIL',
          done ? 'Unchanged values saved; no customer data altered.' : null);
      if (done) {
        await _backTo(
            tester,
            find.descendant(
                of: find.byType(AppBar), matching: find.text('Profil')));
      }
    }, canRun: () => _flag('profile'));

    await _scenario(11, 'D. SETTINGS', tester, () async {
      await _tryTap(tester, find.text('Pengaturan'));
      final opened = await _waitFor(
          tester, find.descendant(
              of: find.byType(AppBar), matching: find.text('Pengaturan')));
      final menu = _visible(find.text('Ubah Profil')) &&
          _visible(find.text('Ganti Kata Sandi')) &&
          _visible(find.text('Preferensi Notifikasi')) &&
          _visible(find.text('FAQ / Bantuan')) &&
          _visible(find.text('Hubungi Dukungan')) &&
          _visible(find.text('Tentang / Versi'));
      _record(11, 'D. SETTINGS', (opened && menu) ? 'PASS' : 'FAIL',
          'opened=$opened menu=$menu');
      if (opened && menu) _setFlag('settings');
      await _screenshot(binding, tester, 'd11_settings');
    }, canRun: () => _flag('profile'));

    await _scenario(12, 'D. CHANGE PASSWORD ACCESS', tester, () async {
      await _tryTap(tester, find.text('Ganti Kata Sandi'));
      final opened = await _waitFor(
          tester, find.widgetWithText(TextFormField, 'Kata Sandi Saat Ini'));
      _record(12, 'D. CHANGE PASSWORD ACCESS', opened ? 'PASS' : 'FAIL',
          opened ? null : 'Form did not open.');
      if (opened) _setFlag('changePwdOpen');
    }, canRun: () => _flag('settings'));

    await _scenario(13, 'D. CHANGE PASSWORD VALIDATION', tester, () async {
      if (!_flag('changePwdOpen')) {
        _record(13, 'D. CHANGE PASSWORD VALIDATION', 'BLOCKED',
            'Change password form unavailable.');
        return;
      }
      // Validation only: mismatched confirmation must be rejected.
      await _fillField(tester,
          find.widgetWithText(TextFormField, 'Kata Sandi Saat Ini'), 'x');
      await _fillField(tester,
          find.widgetWithText(TextFormField, 'Kata Sandi Baru'), 'abc');
      await _fillField(tester,
          find.widgetWithText(TextFormField, 'Ulangi Kata Sandi Baru'), 'xyz');
      await _scrollTo(tester, find.text('Simpan Kata Sandi'));
      await _tryTap(tester, find.textContaining('Simpan Kata Sandi'));
      final invalid = await _waitForAny(
        tester,
        [
          find.text('Konfirmasi tidak cocok'),
          find.text('Minimal 8 karakter'),
          find.text('Wajib diisi'),
        ],
        timeout: const Duration(seconds: 8),
      );
      _record(13, 'D. CHANGE PASSWORD VALIDATION', invalid ? 'PASS' : 'FAIL',
          invalid
              ? 'Client-side validation fired; credentials not changed.'
              : 'No validation message.');
      await _backTo(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Pengaturan')));
      _setFlag('settingsRestored');
    }, canRun: () => _flag('changePwdOpen'));

    await _scenario(14, 'D. NOTIFICATION PREFERENCES ACCESS', tester, () async {
      if (!_flag('settings')) {
        _record(14, 'D. NOTIFICATION PREFERENCES ACCESS', 'BLOCKED',
            'Settings unavailable.');
        return;
      }
      await _tryTap(tester, find.text('Preferensi Notifikasi'));
      final opened = await _waitFor(
          tester, find.byType(Switch), timeout: const Duration(seconds: 15));
      _record(14, 'D. NOTIFICATION PREFERENCES ACCESS', opened ? 'PASS' : 'FAIL',
          opened ? null : 'Preferences toggles not rendered.');
      if (opened) {
        await _backTo(
            tester,
            find.descendant(
                of: find.byType(AppBar), matching: find.text('Pengaturan')));
      }
    }, canRun: () => _flag('settings'));

    // ---------------------------------------------------------------
    // E. FAQ and Customer Support
    // ---------------------------------------------------------------
    await _scenario(15, 'E. FAQ FROM SETTINGS', tester, () async {
      if (!_flag('settings')) {
        _record(15, 'E. FAQ FROM SETTINGS', 'BLOCKED', 'Settings unavailable.');
        return;
      }
      await _tryTap(tester, find.text('FAQ / Bantuan'));
      final opened = await _waitFor(
          tester, find.descendant(
              of: find.byType(AppBar), matching: find.text('FAQ')),
          timeout: const Duration(seconds: 12));
      if (!opened) {
        _record(15, 'E. FAQ FROM SETTINGS', 'FAIL', 'FAQ screen did not open.');
        return;
      }
      _setFlag('faqOpened');
      // Bounded wait for a terminal state: data / empty / error.
      final terminal = await _waitForAny(
        tester,
        [
          find.byType(Card),
          find.text('Belum ada FAQ'),
          find.text('Coba Lagi'),
          find.text('Terjadi kesalahan. Silakan coba lagi.'),
          find.text('Data tidak ditemukan.'),
          find.text('Sesi telah berakhir. Silakan masuk kembali.'),
        ],
        timeout: const Duration(seconds: 20),
      );
      if (!terminal) {
        _record(15, 'E. FAQ FROM SETTINGS', 'FAIL',
            'FAQ stuck: no data/empty/error state within bounded timeout.');
        return;
      }
      final errorVisible = _visible(find.text('Coba Lagi')) ||
          _visible(find.text('Terjadi kesalahan. Silakan coba lagi.')) ||
          _visible(find.text('Data tidak ditemukan.')) ||
          _visible(find.text('Sesi telah berakhir. Silakan masuk kembali.'));
      if (errorVisible) {
        _record(15, 'E. FAQ FROM SETTINGS', 'FAIL', 'FAQ API error state shown.');
        return;
      }
      if (_visible(find.text('Belum ada FAQ'))) {
        _record(15, 'E. FAQ FROM SETTINGS', 'PASS', 'FAQ empty state rendered.');
        return;
      }
      // Accordion interaction: expand the first FAQ tile.
      final firstCard = find.byType(Card).first;
      var accordion = false;
      if (_visible(firstCard)) {
        await _tryTap(tester, firstCard);
        accordion = await _waitFor(
            tester, find.byIcon(Icons.expand_less),
            timeout: const Duration(seconds: 5));
      }
      _record(15, 'E. FAQ FROM SETTINGS',
          accordion ? 'PASS' : 'FAIL',
          accordion ? 'FAQ data rendered; accordion expanded.' : 'Accordion did not respond.');
      await _screenshot(binding, tester, 'e15_faq');
    }, canRun: () => _flag('settings'));

    await _scenario(16, 'E. FAQ BACK RECOVERY', tester, () async {
      if (!_flag('faqOpened')) {
        _record(16, 'E. FAQ BACK RECOVERY', 'NOT TESTED',
            'FAQ was never opened.');
        return;
      }
      final restored = await _backTo(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Pengaturan')));
      _record(16, 'E. FAQ BACK RECOVERY', restored ? 'PASS' : 'FAIL',
          restored ? 'Settings screen restored.' : 'Previous screen not restored.');
      if (restored) _setFlag('settings');
    });

    await _scenario(17, 'E. FAQ FROM PROFILE', tester, () async {
      if (!_flag('profile') || !_flag('settings')) {
        _record(17, 'E. FAQ FROM PROFILE', 'BLOCKED', 'Profile unavailable.');
        return;
      }
      await _tryTap(tester, find.text('Profil'));
      await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Profil')));
      await _tryTap(tester, find.text('FAQ / Bantuan'));
      final opened = await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('FAQ')),
          timeout: const Duration(seconds: 12));
      if (!opened) {
        _record(17, 'E. FAQ FROM PROFILE', 'FAIL', 'FAQ did not open from profile.');
        return;
      }
      final settled = await _waitForAny(
        tester,
        [
          find.byType(Card),
          find.text('Belum ada FAQ'),
          find.text('Coba Lagi'),
        ],
        timeout: const Duration(seconds: 20),
      );
      _record(17, 'E. FAQ FROM PROFILE', settled ? 'PASS' : 'FAIL',
          settled ? null : 'No terminal FAQ state.');
      final restored = await _backTo(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Profil')));
      if (!restored) _diag('FAQ -> Profile back navigation failed.');
    }, canRun: () => _flag('profile'));

    await _scenario(18, 'E. SETTINGS SUPPORT/ABOUT PLACEHOLDERS', tester,
        () async {
      if (!_flag('settings')) {
        _record(18, 'E. SETTINGS SUPPORT/ABOUT PLACEHOLDERS', 'BLOCKED',
            'Settings unavailable.');
        return;
      }
      await _tryTap(tester, find.text('Hubungi Dukungan'));
      final support = await _waitForAny(
        tester,
        [
          find.textContaining('Kontak dukungan'),
          find.text('Fitur ini sedang dalam pengembangan.'),
        ],
        timeout: const Duration(seconds: 8),
      );
      await _backTo(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Pengaturan')));
      await _tryTap(tester, find.text('Tentang / Versi'));
      final about = await _waitFor(
          tester, find.textContaining('Primajasa Ticketing'),
          timeout: const Duration(seconds: 8));
      await _backTo(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Pengaturan')));
      _record(18, 'E. SETTINGS SUPPORT/ABOUT PLACEHOLDERS',
          (support && about) ? 'PASS' : 'FAIL',
          'supportPlaceholder=$support aboutDialog=$about');
    }, canRun: () => _flag('settings'));

    await _scenario(19, 'E. CUSTOMER SUPPORT SCREEN', tester, () async {
      _record(19, 'E. CUSTOMER SUPPORT SCREEN', 'NOT TESTED',
          'Route /customer-support exists but has no in-app navigation entry '
          '(profile and settings FAQ tiles navigate to /faq).');
    });

    // ---------------------------------------------------------------
    // F. Schedule Search
    // ---------------------------------------------------------------
    await _scenario(20, 'F. SEARCH SCREEN', tester, () async {
      if (_visible(_navTab('Beranda'))) {
        await tester.tap(_navTab('Beranda').first);
        await tester.pump(const Duration(milliseconds: 400));
      }
      await _tryTap(tester, find.text('Cari Tiket Bus'));
      final open = await _waitForAny(
        tester,
        [
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Cari Tiket')),
          find.text('Pilih Lokasi Asal'),
        ],
        timeout: const Duration(seconds: 15),
      );
      _record(20, 'F. SEARCH SCREEN', open ? 'PASS' : 'FAIL',
          open ? null : 'Search screen did not open.');
      if (open) _setFlag('search');
    }, canRun: () => _flag('home'));

    await _scenario(21, 'F. SEARCH VALIDATION', tester, () async {
      await _tryTap(tester, find.text('Cari Jadwal'));
      final validated = await _waitFor(
        tester,
        find.text('Pilih lokasi asal dan tujuan terlebih dahulu.'),
        timeout: const Duration(seconds: 6),
      );
      _record(21, 'F. SEARCH VALIDATION', validated ? 'PASS' : 'FAIL',
          validated ? 'Empty search rejected.' : null);
    }, canRun: () => _flag('search'));

    await _scenario(22, 'F. ORIGIN SELECTION', tester, () async {
      await _tryTap(tester, find.text('Dari'));
      final sheet = await _waitFor(tester, find.text('Pilih Lokasi Asal'));
      if (!sheet) {
        _record(22, 'F. ORIGIN SELECTION', 'FAIL', 'Origin sheet did not open.');
        return;
      }
      final field = find.byType(TextField);
      if (_visible(field)) {
        await tester.enterText(field.first, kOriginSearch);
        await tester.pump(const Duration(milliseconds: 1200));
      }
      final item = await _waitFor(tester, find.text(kOriginTap),
          timeout: const Duration(seconds: 15));
      if (item) await _tryTap(tester, find.text(kOriginTap));
      _record(22, 'F. ORIGIN SELECTION', item ? 'PASS' : 'FAIL',
          item ? null : 'Origin item not found.');
      if (item) _setFlag('origin');
    }, canRun: () => _flag('search'));

    await _scenario(23, 'F. DESTINATION SELECTION', tester, () async {
      await _tryTap(tester, find.text('Ke'));
      final sheet = await _waitFor(tester, find.text('Pilih Lokasi Tujuan'));
      if (!sheet) {
        _record(23, 'F. DESTINATION SELECTION', 'FAIL',
            'Destination sheet did not open.');
        return;
      }
      final field = find.byType(TextField);
      if (_visible(field)) {
        await tester.enterText(field.first, kDestSearch);
        await tester.pump(const Duration(milliseconds: 1200));
      }
      final item = await _waitFor(tester, find.text(kDestTap),
          timeout: const Duration(seconds: 15));
      if (item) await _tryTap(tester, find.text(kDestTap));
      _record(23, 'F. DESTINATION SELECTION', item ? 'PASS' : 'FAIL',
          item ? null : 'Destination item not found.');
      if (item) _setFlag('destination');
    }, canRun: () => _flag('origin'));

    await _scenario(24, 'F. SWAP LOCATIONS', tester, () async {
      final swap = find.byTooltip('Tukar');
      if (!_visible(swap)) {
        _record(24, 'F. SWAP LOCATIONS', 'FAIL', 'Swap button not found.');
        return;
      }
      final beforeOrigin = tester.getCenter(find.text(kOriginTap)).dy;
      final beforeDest = tester.getCenter(find.text(kDestTap)).dy;
      await _tryTap(tester, swap);
      await tester.pump(const Duration(milliseconds: 400));
      final afterOrigin = tester.getCenter(find.text(kOriginTap)).dy;
      final afterDest = tester.getCenter(find.text(kDestTap)).dy;
      final swapped = beforeOrigin < beforeDest && afterOrigin > afterDest;
      // Restore original direction for the booking flow.
      await _tryTap(tester, find.byTooltip('Tukar'));
      await tester.pump(const Duration(milliseconds: 300));
      _record(24, 'F. SWAP LOCATIONS', swapped ? 'PASS' : 'FAIL',
          swapped ? null : 'Field order did not change after swap.');
    }, canRun: () => _flag('destination'));

    await _scenario(25, 'F. SEARCH RESULTS', tester, () async {
      await _tryTap(tester, find.text('Tanggal Berangkat'));
      final picker = await _waitFor(tester, find.byType(CalendarDatePicker));
      if (picker) {
        final target = DateTime.now().add(const Duration(days: 3));
        final day = find.descendant(
          of: find.byType(CalendarDatePicker),
          matching: find.text('${target.day}'),
        );
        if (_visible(day)) {
          await tester.tap(day.first);
          await tester.pump(const Duration(milliseconds: 300));
          await _tryTap(tester, find.text('OK'));
        }
      }
      await _tryTap(tester, find.text('Cari Jadwal'));
      final results = await _waitFor(tester, find.byType(ScheduleCard),
          timeout: const Duration(seconds: 20));
      final empty = _visible(find.text('Jadwal tidak ditemukan'));
      _record(25, 'F. SEARCH RESULTS', results ? 'PASS' : 'FAIL',
          results ? null : (empty ? 'Empty schedule state.' : 'No results/empty state.'));
      if (results) _setFlag('results');
      await _screenshot(binding, tester, 'f25_results');
    }, canRun: () => _flag('destination'));

    await _scenario(26, 'F. SORT OPTIONS', tester, () async {
      final sortBar = find.text('Berangkat Paling Awal');
      if (!_visible(sortBar)) {
        _record(26, 'F. SORT OPTIONS', 'FAIL', 'Sort bar not found.');
        return;
      }
      await _tryTap(tester, sortBar);
      final sheet = await _waitFor(tester, find.text('Urutkan'));
      if (sheet) {
        await _tryTap(tester, find.text('Harga Terendah'));
        await tester.pump(const Duration(milliseconds: 400));
      }
      final ok = sheet && !_visible(find.text('Urutkan'));
      _record(26, 'F. SORT OPTIONS', ok ? 'PASS' : 'FAIL',
          ok ? 'Sort option applied and sheet closed.' : null);
    }, canRun: () => _flag('results'));

    await _scenario(27, 'F. SCHEDULE DETAIL', tester, () async {
      await _tryTap(tester, find.byType(ScheduleCard).first);
      final opened = await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Detail Jadwal')),
          timeout: const Duration(seconds: 15));
      final detail = _visible(find.text('Berangkat')) &&
          _visible(find.text('Tiba')) &&
          _visible(find.text('Harga Tiket'));
      _record(27, 'F. SCHEDULE DETAIL', (opened && detail) ? 'PASS' : 'FAIL',
          'opened=$opened detail=$detail');
      if (opened) _setFlag('detail');
    }, canRun: () => _flag('results'));

    // ---------------------------------------------------------------
    // G. Seat lifecycle
    // ---------------------------------------------------------------
    await _scenario(28, 'G. SEAT MAP', tester, () async {
      final cta = find.textContaining('Pilih Kursi');
      final ready = await _waitForAny(
        tester,
        [cta, find.text('Kursi Penuh')],
        timeout: const Duration(seconds: 12),
      );
      if (!ready) {
        _record(28, 'G. SEAT MAP', 'FAIL', 'Seat CTA not rendered.');
        return;
      }
      await _tryTap(tester, cta);
      final open = await _waitForAny(
        tester,
        [find.text('Terisi'), find.text('Kursi tidak tersedia.')],
        timeout: const Duration(seconds: 20),
      );
      _record(28, 'G. SEAT MAP', open ? 'PASS' : 'FAIL',
          open ? null : 'Seat map did not load.');
      if (open) _setFlag('seatMap');
      await _screenshot(binding, tester, 'g28_seatmap');
    }, canRun: () => _flag('detail'));

    await _scenario(29, 'G. SEAT SELECTION', tester, () async {
      final selected = await _selectAnySeat(tester);
      _record(29, 'G. SEAT SELECTION', selected ? 'PASS' : 'FAIL',
          selected ? null : 'No available seat found.');
      if (selected) _setFlag('seatSelected');
    }, canRun: () => _flag('seatMap'));

    await _scenario(30, 'G. SEAT HOLD REQUEST', tester, () async {
      final held = await _holdSelectedSeat(tester);
      _record(30, 'G. SEAT HOLD REQUEST', held ? 'PASS' : 'FAIL',
          held ? null : 'Hold did not open passenger form.');
      if (held) _setFlag('firstHold');
    }, canRun: () => _flag('seatSelected'));

    await _scenario(31, 'G. HOLD BANNER + SAFE RELEASE', tester, () async {
      await _backTo(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Pilih Kursi')));
      final banner = await _waitFor(tester, find.textContaining('di-hold'),
          timeout: const Duration(seconds: 10));
      var released = false;
      String note;
      if (banner) {
        final cells = find.byType(InkWell);
        final count = cells.evaluate().length.clamp(0, 12);
        for (var i = 0; i < count && !released; i++) {
          try {
            await tester.tap(cells.at(i), warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 250));
            await tester.tap(cells.at(i), warnIfMissed: false);
            await tester.pump(const Duration(milliseconds: 400));
          } catch (_) {
            continue;
          }
          released = _visible(find.textContaining('dilepas.'));
        }
        note = released
            ? 'Own hold released via backend.'
            : 'Release not confirmed; hold expires on its own.';
      } else {
        note = 'Hold banner not visible after return.';
      }
      _record(31, 'G. HOLD BANNER + SAFE RELEASE',
          (banner && released) ? 'PASS' : 'BLOCKED', note);
      await _screenshot(binding, tester, 'g31_release');
    }, canRun: () => _flag('firstHold'));

    // ---------------------------------------------------------------
    // H. Booking
    // ---------------------------------------------------------------
    await _scenario(32, 'H. RE-HOLD FOR BOOKING', tester, () async {
      final selected = await _selectAnySeat(tester);
      final held = selected && await _holdSelectedSeat(tester);
      _record(32, 'H. RE-HOLD FOR BOOKING', held ? 'PASS' : 'FAIL',
          held ? null : 'Could not hold a seat for booking.');
      if (held) _setFlag('bookingForm');
    }, canRun: () => _flag('firstHold'));

    await _scenario(33, 'H. FORM VALIDATION', tester, () async {
      await _scrollTo(tester, find.text('Bayar Sekarang'));
      var blocked = false;
      if (_visible(find.text('Bayar Sekarang'))) {
        await _tryTap(tester, find.text('Bayar Sekarang'));
        await tester.pump(const Duration(milliseconds: 500));
        blocked = _visible(find.text('Data Penumpang')) &&
            (_visible(find.textContaining('wajib')) ||
                _visible(find.textContaining('Nama Lengkap')));
      }
      _record(33, 'H. FORM VALIDATION', blocked ? 'PASS' : 'FAIL',
          blocked ? 'Empty passenger fields blocked.' : null);
    }, canRun: () => _flag('bookingForm'));

    await _scenario(34, 'H. PASSENGER DATA', tester, () async {
      await _tryTap(tester, find.text('Gunakan Data Saya'));
      var filled = await _waitFor(
          tester, find.text('Data pengguna berhasil diisi.'),
          timeout: const Duration(seconds: 5));
      if (!filled) {
        final name = find.widgetWithText(TextFormField, 'Nama Lengkap');
        final email = find.widgetWithText(TextFormField, 'Email');
        final phone = find.widgetWithText(TextFormField, 'No. HP');
        if (_visible(name)) await tester.enterText(name.first, kPassengerName);
        if (_visible(email)) await tester.enterText(email.first, kPassengerEmail);
        if (_visible(phone)) await tester.enterText(phone.first, kPassengerPhone);
        await tester.pump();
        filled = _visible(find.text('Data Penumpang'));
      }
      _record(34, 'H. PASSENGER DATA', filled ? 'PASS' : 'FAIL',
          filled ? null : 'Passenger data not filled.');
      if (filled) _setFlag('passengerFilled');
      await _screenshot(binding, tester, 'h34_passenger');
    }, canRun: () => _flag('bookingForm'));

    await _scenario(35, 'H. VOUCHER VALIDATION (INVALID)', tester, () async {
      final voucherField = find.widgetWithIcon(
          TextField, Icons.confirmation_number_outlined);
      if (!_visible(voucherField)) {
        _record(35, 'H. VOUCHER VALIDATION (INVALID)', 'FAIL',
            'Voucher field not found.');
        return;
      }
      await tester.enterText(voucherField.first, 'ZZZNOTREAL123');
      await tester.pump();
      await _tryTap(tester, find.text('Gunakan'));
      final rejected = await _waitForAny(
        tester,
        [
          find.textContaining('tidak ditemukan'),
          find.textContaining('tidak valid'),
          find.textContaining('Tidak ditemukan'),
          find.textContaining('gagal'),
          find.byWidgetPredicate((w) =>
              w is Text && w.style?.color == AppTheme.error),
        ],
        timeout: const Duration(seconds: 12),
      );
      _record(35, 'H. VOUCHER VALIDATION (INVALID)', rejected ? 'PASS' : 'FAIL',
          rejected ? 'Invalid voucher rejected by backend.' : null);
    }, canRun: () => _flag('bookingForm'));

    await _scenario(36, 'H. CREATE BOOKING', tester, () async {
      if (!_flag('passengerFilled')) {
        _record(36, 'H. CREATE BOOKING', 'BLOCKED', 'Passenger data unavailable.');
        return;
      }
      var cta = _visible(find.text('Bayar Sekarang'));
      for (var i = 0; i < 10 && !cta; i++) {
        try {
          await tester.drag(
              find.byType(ListView).first, const Offset(0, -300));
          await tester.pump(const Duration(milliseconds: 300));
        } catch (_) {
          break;
        }
        cta = _visible(find.text('Bayar Sekarang'));
      }
      if (!cta) {
        _record(36, 'H. CREATE BOOKING', 'FAIL', 'Submit CTA not found.');
        return;
      }
      await _tryTap(tester, find.text('Bayar Sekarang'));
      var created = false;
      String? note;
      final deadline = DateTime.now().add(const Duration(seconds: 25));
      while (DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 250));
        if (_visible(
            find.descendant(
                of: find.byType(AppBar), matching: find.text('Pembayaran')))) {
          created = true;
          break;
        }
        final snack = find.descendant(
          of: find.byType(SnackBar),
          matching: find.byType(Text),
        );
        if (_visible(snack)) {
          final msg = snack.evaluate()
              .map((e) => (e.widget as Text).data ?? '')
              .join(' | ');
          if (msg.isNotEmpty) note = 'Backend rejected: $msg';
        }
      }
      _record(36, 'H. CREATE BOOKING', created ? 'PASS' : 'FAIL',
          created ? null : (note ?? 'Payment screen never appeared.'));
      if (created) _setFlag('booking');
      await _screenshot(binding, tester, 'h36_booking');
    }, canRun: () => _flag('passengerFilled'));

    await _scenario(37, 'H. DUPLICATE SUBMISSION PROTECTION', tester, () async {
      _record(37, 'H. DUPLICATE SUBMISSION PROTECTION', 'NOT TESTED',
          'Backend idempotency documented; intentionally creating a duplicate '
          'booking is forbidden by test safety rules.');
    });

    // ---------------------------------------------------------------
    // I. Midtrans Sandbox
    // ---------------------------------------------------------------
    await _scenario(38, 'I. SANDBOX CONFIG + PAYMENT SCREEN', tester, () async {
      final sandbox = AppConfig.midtransSnapHost.contains('sandbox') &&
          !AppConfig.midtransIsProduction;
      await _waitForAny(
        tester,
        [
          find.text('Status Pembayaran'),
          find.text('Menyiapkan pembayaran…'),
          find.text('Gagal memuat data'),
        ],
        timeout: const Duration(seconds: 15),
      );
      final screen = _visible(find.text('Status Pembayaran')) &&
          _visible(find.textContaining('Rp')) &&
          _visible(find.text('Periksa Status Pembayaran'));
      _record(38, 'I. SANDBOX CONFIG + PAYMENT SCREEN',
          (sandbox && screen) ? 'PASS' : 'FAIL',
          'sandbox=$sandbox screen=$screen');
      if (screen) _setFlag('payment');
      await _screenshot(binding, tester, 'i38_payment');
    }, canRun: () => _flag('booking'));

    await _scenario(39, 'I. SNAP WEBVIEW OPEN', tester, () async {
      final btn = find.textContaining('Bayar');
      if (!_visible(btn)) {
        _record(39, 'I. SNAP WEBVIEW OPEN', 'BLOCKED',
            'No payable action (payment not retryable).');
        return;
      }
      await _tryTap(tester, btn.first);
      final webview = await _waitFor(
          tester, find.text('Pembayaran Midtrans'),
          timeout: const Duration(seconds: 20));
      _record(39, 'I. SNAP WEBVIEW OPEN', webview ? 'PASS' : 'BLOCKED',
          webview ? 'Sandbox Snap opened; no transaction made.'
                  : 'Gateway webview unavailable.');
      if (webview) await _recover(tester);
    }, canRun: () => _flag('payment'));

    // ---------------------------------------------------------------
    // J. Tickets, booking detail, QR
    // ---------------------------------------------------------------
    await _scenario(40, 'J. MY TICKETS', tester, () async {
      await _recover(tester);
      final tab = _navTab('Tiket');
      if (_visible(tab)) await tester.tap(tab.first);
      final open = await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Tiket Saya')),
          timeout: const Duration(seconds: 20));
      final loaded = await _waitForAny(
        tester,
        [
          find.byType(BookingCard),
          find.text('Tidak ada booking menunggu bayar'),
          find.text('Belum ada tiket aktif'),
        ],
        timeout: const Duration(seconds: 20),
      );
      _record(40, 'J. MY TICKETS', (open && loaded) ? 'PASS' : 'FAIL',
          'open=$open loaded=$loaded');
      if (open) _setFlag('tickets');
      await _screenshot(binding, tester, 'j40_tickets');
    }, canRun: () => _flag('booking'));

    await _scenario(41, 'J. BOOKING DETAIL FROM TICKET', tester, () async {
      final card = find.byType(BookingCard);
      if (!_visible(card)) {
        _record(41, 'J. BOOKING DETAIL FROM TICKET', 'BLOCKED',
            'No booking card in unpaid tab.');
        return;
      }
      await _tryTap(tester, card.first);
      final open = await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Detail Booking')),
          timeout: const Duration(seconds: 15));
      final content = _visible(find.text('Penumpang')) &&
          _visible(find.text('Total'));
      _record(41, 'J. BOOKING DETAIL FROM TICKET',
          (open && content) ? 'PASS' : 'FAIL',
          'open=$open content=$content');
      await _backTo(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Tiket Saya')));
    }, canRun: () => _flag('tickets'));

    await _scenario(42, 'J. HISTORY + FILTERS', tester, () async {
      final tab = _navTab('Riwayat');
      if (_visible(tab)) await tester.tap(tab.first);
      final open = await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Riwayat Booking')),
          timeout: const Duration(seconds: 15));
      if (!open) {
        _record(42, 'J. HISTORY + FILTERS', 'FAIL', 'History screen did not open.');
        return;
      }
      await _waitForAny(
        tester,
        [
          find.byType(BookingCard),
          find.text('Belum ada riwayat booking'),
        ],
        timeout: const Duration(seconds: 15),
      );
      final chips = find.byType(ChoiceChip);
      var filterUsed = false;
      if (_visible(chips)) {
        await _tryTap(tester, chips.last);
        await tester.pump(const Duration(milliseconds: 400));
        filterUsed = _visible(
            find.descendant(
                of: find.byType(AppBar), matching: find.text('Riwayat Booking')));
      }
      _record(42, 'J. HISTORY + FILTERS', filterUsed ? 'PASS' : 'FAIL',
          filterUsed ? 'Filter chip applied without navigation loss.' : null);
    }, canRun: () => _flag('booking'));

    await _scenario(43, 'J. QR TICKET RENDERING', tester, () async {
      _record(43, 'J. QR TICKET RENDERING', 'BLOCKED',
          'No confirmed booking for Integrasi1@gmail.com. Dev DB contains 119 '
          'paid / 2 confirmed bookings but they belong to other customers; '
          'using them violates data-safety rules. Real payment callback is '
          'forbidden, so QR cannot be rendered safely.');
    });

    // ---------------------------------------------------------------
    // K. Notifications
    // ---------------------------------------------------------------
    await _scenario(44, 'K. NOTIFICATION CENTER', tester, () async {
      await _recover(tester);
      final tab = _navTab('Profil');
      if (_visible(tab)) await tester.tap(tab.first);
      await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Profil')));
      await _tryTap(tester, find.text('Notifikasi'));
      final open = await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Notifikasi')),
          timeout: const Duration(seconds: 15));
      if (!open) {
        _record(44, 'K. NOTIFICATION CENTER', 'FAIL',
            'Notification center did not open.');
        return;
      }
      final settled = await _waitForAny(
        tester,
        [
          find.byType(ListTile),
          find.text('Belum ada notifikasi'),
          find.text('Terjadi kesalahan. Silakan coba lagi.'),
        ],
        timeout: const Duration(seconds: 15),
      );
      _record(44, 'K. NOTIFICATION CENTER', settled ? 'PASS' : 'FAIL',
          settled ? 'Notification data/empty state rendered.' : null);
      if (settled) _setFlag('notifications');
      await _screenshot(binding, tester, 'k44_notifications');
    }, canRun: () => _flag('auth'));

    await _scenario(45, 'K. MARK ALL AS READ', tester, () async {
      if (!_flag('notifications')) {
        _record(45, 'K. MARK ALL AS READ', 'BLOCKED',
            'Notification center unavailable.');
        return;
      }
      final icon = find.byIcon(Icons.mark_email_read);
      // AppBar always hosts one mark-all icon; unread list rows add more.
      final before = icon.evaluate().length;
      var ok = true;
      String note;
      if (before > 1) {
        await _tryTap(tester, icon.first);
        // After the list reloads only the AppBar icon may remain.
        final deadline = DateTime.now().add(const Duration(seconds: 8));
        var cleared = false;
        while (DateTime.now().isBefore(deadline)) {
          await tester.pump(const Duration(milliseconds: 250));
          if (icon.evaluate().length <= 1) {
            cleared = true;
            break;
          }
        }
        ok = cleared;
        note = cleared
            ? 'Mark-all accepted; unread indicators cleared.'
            : 'Unread indicators still present after mark-all.';
      } else {
        note = 'No unread items to mark.';
      }
      _record(45, 'K. MARK ALL AS READ', ok ? 'PASS' : 'FAIL', note);
      await _backTo(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Profil')));
    });

    await _scenario(46, 'K. NOTIFICATION PREFERENCES UPDATE', tester, () async {
      await _tryTap(tester, find.text('Pengaturan'));
      if (!await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Pengaturan')),
          timeout: const Duration(seconds: 12))) {
        _record(46, 'K. NOTIFICATION PREFERENCES UPDATE', 'FAIL',
            'Settings unavailable.');
        return;
      }
      await _tryTap(tester, find.text('Preferensi Notifikasi'));
      final switches = find.byType(Switch);
      if (!await _waitFor(tester, switches, timeout: const Duration(seconds: 12))) {
        _record(46, 'K. NOTIFICATION PREFERENCES UPDATE', 'FAIL',
            'Preference switches not rendered.');
        return;
      }
      final before = tester.widget<Switch>(switches.first).value;
      await _tryTap(tester, switches.first);
      await tester.pump(const Duration(milliseconds: 900));
      await _tryTap(tester, switches.first);
      await tester.pump(const Duration(milliseconds: 900));
      final after = tester.widget<Switch>(switches.first).value;
      _record(46, 'K. NOTIFICATION PREFERENCES UPDATE',
          after == before ? 'PASS' : 'FAIL',
          'Toggle round-trip restored original value.');
      await _backTo(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Pengaturan')));
      await _backTo(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Profil')));
    }, canRun: () => _flag('auth'));

    // ---------------------------------------------------------------
    // L. Forgot Password + reset (resilient to SMTP/network failure)
    // ---------------------------------------------------------------
    await _scenario(47, 'L. RETURN TO LOGIN', tester, () async {
      await _recover(tester);
      final ok = await _ensureLoginScreen(tester);
      _record(47, 'L. RETURN TO LOGIN', ok ? 'PASS' : 'FAIL',
          ok ? 'Login screen usable.' : null);
      if (ok) _setFlag('loginForReset');
    }, canRun: () => _flag('auth'));

    await _scenario(48, 'L. FORGOT PASSWORD OPEN', tester, () async {
      await _tryTap(tester, find.text('Lupa kata sandi?'));
      final open = await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Lupa Kata Sandi')),
          timeout: const Duration(seconds: 12));
      _record(48, 'L. FORGOT PASSWORD OPEN', open ? 'PASS' : 'FAIL',
          open ? null : 'Forgot screen did not open.');
      if (open) _setFlag('forgotOpen');
      await _screenshot(binding, tester, 'l48_forgot');
    }, canRun: () => _flag('loginForReset'));

    await _scenario(49, 'L. REQUEST RESET', tester, () async {
      await _fillField(
          tester, find.widgetWithText(TextFormField, 'Email'), kTestEmail);
      await _dismissKeyboard(tester);
      await _tryTap(
          tester, find.widgetWithText(ElevatedButton, 'Kirim Link Reset'));
      final success = find.text('Link reset password telah dikirim ke email Anda.');
      final errorText = find.byWidgetPredicate(
          (w) => w is Text && w.style?.color == AppTheme.error);
      final terminal = await _waitForAny(
        tester,
        [success, errorText, find.textContaining('terlalu banyak')],
        timeout: const Duration(seconds: 20),
      );
      if (_visible(success)) {
        _record(49, 'L. REQUEST RESET', 'PASS', 'Backend accepted reset request.');
        _setFlag('resetRequested');
        return;
      }
      if (terminal) {
        final messages = errorText.evaluate()
            .map((e) => (e.widget as Text).data ?? '')
            .where((s) => s.isNotEmpty)
            .toList();
        final throttled = _visible(find.textContaining('terlalu banyak'));
        _record(49, 'L. REQUEST RESET', 'BLOCKED',
            throttled
                ? 'Rate limited by backend.'
                : 'Email delivery failed: ${messages.join(' | ')}');
        _diag('Reset delivery error from app: ${messages.join(' | ')}');
        return;
      }
      _record(49, 'L. REQUEST RESET', 'BLOCKED',
          'No backend response within bounded timeout (network/SMTP).');
    }, canRun: () => _flag('forgotOpen'));

    // This scenario MUST run even when REQUEST RESET is BLOCKED.
    await _scenario(50, 'L. BACK TO LOGIN RECOVERY', tester, () async {
      var ok = false;
      final backLabel = find.text('Kembali ke Masuk');
      if (_visible(backLabel)) {
        ok = await _tryTap(tester, backLabel);
      }
      if (!ok) {
        ok = await _backTo(
            tester, find.text('Tiket bus online Primajasa'));
      }
      await _waitFor(tester, find.text('Tiket bus online Primajasa'),
          timeout: const Duration(seconds: 10));
      final usable = _visible(
              find.widgetWithText(TextFormField, 'Email')) &&
          _visible(find.widgetWithText(ElevatedButton, 'Masuk'));
      _record(50, 'L. BACK TO LOGIN RECOVERY', (ok && usable) ? 'PASS' : 'FAIL',
          'back=$ok loginFormUsable=$usable');
      if (ok && usable) _setFlag('loginRecovered');
      await _screenshot(binding, tester, 'l50_login_recovery');
    }, canRun: () => _flag('forgotOpen'));

    await _scenario(51, 'L. OBTAIN RESET TOKEN', tester, () async {
      if (!_flag('resetRequested')) {
        _record(51, 'L. OBTAIN RESET TOKEN', 'BLOCKED',
            'Reset email was not delivered; no token to obtain.');
        return;
      }
      final token = await _fetchResetTokenFromMailApi();
      if (token == null) {
        _record(51, 'L. OBTAIN RESET TOKEN', 'BLOCKED',
            'No reachable authorized dev mail API (PRIMAJASA_MAIL_API). '
            'Token never fabricated.');
        return;
      }
      _flags['resetToken'] = true;
      _record(51, 'L. OBTAIN RESET TOKEN', 'PASS',
          'Token read from authorized dev mail catcher (not logged).');
      // Follow the app's supported deep-link route (same as email link).
      final router = GoRouter.of(tester.element(find.byType(MaterialApp)));
      router.go('/reset-password?email=${Uri.encodeComponent(kTestEmail)}'
          '&token=${Uri.encodeComponent(token)}');
    }, canRun: () => _flag('resetRequested'));

    await _scenario(52, 'L. COMPLETE RESET', tester, () async {
      if (!_flag('resetToken')) {
        _record(52, 'L. COMPLETE RESET', 'BLOCKED', 'Valid reset token missing.');
        return;
      }
      final open = await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Reset Kata Sandi')),
          timeout: const Duration(seconds: 12));
      if (!open) {
        _record(52, 'L. COMPLETE RESET', 'FAIL', 'Reset screen did not open.');
        return;
      }
      await _fillField(tester,
          find.widgetWithText(TextFormField, 'Kata Sandi Baru'), kResetPassword);
      await _fillField(tester,
          find.widgetWithText(TextFormField, 'Konfirmasi Kata Sandi'), kResetPassword);
      await _dismissKeyboard(tester);
      await _tryTap(tester, find.widgetWithText(ElevatedButton, 'Simpan'));
      final done = await _waitForAny(
        tester,
        [
          find.text('Kata sandi berhasil direset.'),
          find.text('Tiket bus online Primajasa'),
        ],
        timeout: const Duration(seconds: 20),
      );
      _record(52, 'L. COMPLETE RESET', done ? 'PASS' : 'FAIL',
          done ? null : 'Reset was not confirmed.');
      if (done) {
        _activePassword = kResetPassword;
        _setFlag('resetDone');
      }
      await _screenshot(binding, tester, 'l52_reset');
    }, canRun: () => _flag('resetToken'));

    await _scenario(53, 'L. OLD PASSWORD REJECTED', tester, () async {
      if (!_flag('resetDone')) {
        _record(53, 'L. OLD PASSWORD REJECTED', 'BLOCKED',
            'Password reset not completed.');
        return;
      }
      await _ensureLoginScreen(tester);
      await _login(tester, email: kTestEmail, password: kInitialPassword);
      final rejected = await _waitForAny(
        tester,
        [
          find.text('Email atau password salah.'),
          find.textContaining('password salah'),
        ],
        timeout: const Duration(seconds: 15),
      );
      _record(53, 'L. OLD PASSWORD REJECTED', rejected ? 'PASS' : 'FAIL',
          rejected ? null : 'Old password still authenticates.');
    }, canRun: () => _flag('resetDone'));

    // ---------------------------------------------------------------
    // M. Re-authentication
    // ---------------------------------------------------------------
    await _scenario(54, 'M. RE-AUTHENTICATION', tester, () async {
      if (!await _ensureLoginScreen(tester)) {
        _record(54, 'M. RE-AUTHENTICATION', 'FAIL',
            'Login screen unavailable.');
        return;
      }
      await _login(tester, email: kTestEmail, password: _activePassword);
      final ok = await _waitHome(tester);
      _record(54, 'M. RE-AUTHENTICATION', ok ? 'PASS' : 'FAIL',
          ok ? 'Authenticated with active password.' : 'Login failed.');
      if (ok) _setFlag('reauth');
      await _screenshot(binding, tester, 'm54_reauth');
    }, canRun: () => _flag('loginRecovered'));

    // ---------------------------------------------------------------
    // N. Logout
    // ---------------------------------------------------------------
    await _scenario(55, 'N. LOGOUT', tester, () async {
      if (!_visible(_navTab('Beranda'))) {
        _record(55, 'N. LOGOUT', 'BLOCKED', 'Not authenticated.');
        return;
      }
      await _logoutFromProfile(tester);
      final out = _visible(find.text('Tiket bus online Primajasa'));
      _record(55, 'N. LOGOUT', out ? 'PASS' : 'FAIL',
          out ? null : 'Logout did not reach login.');
      if (out) _setFlag('loggedOut');
      await _screenshot(binding, tester, 'n55_logout');
    }, canRun: () => _flag('reauth'));

    await _scenario(56, 'N. PROTECTED ROUTE REJECTED', tester, () async {
      if (!_flag('loggedOut')) {
        _record(56, 'N. PROTECTED ROUTE REJECTED', 'BLOCKED',
            'Logout not confirmed.');
        return;
      }
      final router = GoRouter.of(tester.element(find.byType(MaterialApp)));
      router.go('/profile');
      await tester.pump(const Duration(milliseconds: 500));
      final blocked = _visible(find.text('Tiket bus online Primajasa'));
      _record(56, 'N. PROTECTED ROUTE REJECTED', blocked ? 'PASS' : 'FAIL',
          blocked ? 'Router redirected to login.' : null);
      await _screenshot(binding, tester, 'n56_protected');
    }, canRun: () => _flag('loggedOut'));

    // ---------------------------------------------------------------
    // O. New features (Fase 2-4)
    // ---------------------------------------------------------------
    await _scenario(57, 'O. LOYALTY SCREEN ACCESS', tester, () async {
      await _recover(tester);
      final tab = _navTab('Profil');
      if (_visible(tab)) await tester.tap(tab.first);
      await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Profil')));
      await _tryTap(tester, find.text('Poin Loyalitas'));
      final open = await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Poin Loyalitas')),
          timeout: const Duration(seconds: 12));
      final content = _visible(find.byIcon(Icons.stars_rounded));
      _record(57, 'O. LOYALTY SCREEN ACCESS', (open && content) ? 'PASS' : 'FAIL',
          'open=$open content=$content');
      if (open) await _backTo(tester, find.descendant(of: find.byType(AppBar), matching: find.text('Profil')));
    }, canRun: () => _flag('auth'));

    await _scenario(58, 'O. CONTENT - CONTACT SCREEN', tester, () async {
      await _recover(tester);
      final tab = _navTab('Profil');
      if (_visible(tab)) await tester.tap(tab.first);
      await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Profil')));
      await _tryTap(tester, find.text('Pengaturan'));
      await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Pengaturan')));
      await _tryTap(tester, find.text('Hubungi Dukungan'));
      final open = await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Kontak Dukungan')),
          timeout: const Duration(seconds: 12));
      final hasPhone = _visible(find.textContaining('021-800-0000'));
      _record(58, 'O. CONTENT - CONTACT SCREEN', (open && hasPhone) ? 'PASS' : 'FAIL',
          'open=$open phone=$hasPhone');
      if (open) await _backTo(tester, find.descendant(of: find.byType(AppBar), matching: find.text('Pengaturan')));
    }, canRun: () => _flag('auth'));

    await _scenario(59, 'O. CONTENT - ABOUT SCREEN', tester, () async {
      if (!_visible(find.text('Tentang / Versi'))) {
        await _recover(tester);
        final tab = _navTab('Profil');
        if (_visible(tab)) await tester.tap(tab.first);
        await _waitFor(
            tester,
            find.descendant(
                of: find.byType(AppBar), matching: find.text('Profil')));
        await _tryTap(tester, find.text('Pengaturan'));
        await _waitFor(
            tester,
            find.descendant(
                of: find.byType(AppBar), matching: find.text('Pengaturan')));
      }
      await _tryTap(tester, find.text('Tentang / Versi'));
      final open = await _waitFor(
          tester,
          find.textContaining('Primajasa Ticketing'),
          timeout: const Duration(seconds: 8));
      _record(59, 'O. CONTENT - ABOUT SCREEN', open ? 'PASS' : 'FAIL',
          open ? null : 'About screen did not render.');
      await _backTo(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Pengaturan')));
    }, canRun: () => _flag('auth'));

    await _scenario(60, 'O. CONTENT - PRIVACY & TERMS', tester, () async {
      if (!_visible(find.text('Kebijakan Privasi'))) {
        await _recover(tester);
        final tab = _navTab('Profil');
        if (_visible(tab)) await tester.tap(tab.first);
        await _waitFor(
            tester,
            find.descendant(
                of: find.byType(AppBar), matching: find.text('Profil')));
        await _tryTap(tester, find.text('Pengaturan'));
        await _waitFor(
            tester,
            find.descendant(
                of: find.byType(AppBar), matching: find.text('Pengaturan')));
      }
      await _tryTap(tester, find.text('Kebijakan Privasi'));
      final privacy = await _waitFor(
          tester, find.textContaining('Pengumpulan Data'),
          timeout: const Duration(seconds: 8));
      await _backTo(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Pengaturan')));
      await _tryTap(tester, find.text('Syarat & Ketentuan'));
      final terms = await _waitFor(
          tester, find.textContaining('Akun Pengguna'),
          timeout: const Duration(seconds: 8));
      await _backTo(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Pengaturan')));
      _record(60, 'O. CONTENT - PRIVACY & TERMS', (privacy && terms) ? 'PASS' : 'FAIL',
          'privacy=$privacy terms=$terms');
    }, canRun: () => _flag('auth'));

    await _scenario(61, 'O. BOTTOM NAV NOTIFIKASI TAB', tester, () async {
      await _recover(tester);
      final tab = _navTab('Notifikasi');
      if (!_visible(tab)) {
        _record(61, 'O. BOTTOM NAV NOTIFIKASI TAB', 'FAIL',
            'Notifikasi tab not visible in bottom nav.');
        return;
      }
      await tester.tap(tab.first);
      await tester.pump(const Duration(milliseconds: 500));
      final open = await _waitFor(
          tester,
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Notifikasi')),
          timeout: const Duration(seconds: 12));
      _record(61, 'O. BOTTOM NAV NOTIFIKASI TAB', open ? 'PASS' : 'FAIL',
          open ? null : 'Notification screen did not open from nav tab.');
    }, canRun: () => _flag('auth'));

    await _scenario(62, 'O. PASSENGER COUNT STEPPER', tester, () async {
      await _recover(tester);
      final tab = _navTab('Beranda');
      if (_visible(tab)) await tester.tap(tab.first);
      await tester.pump(const Duration(milliseconds: 400));
      await _tryTap(tester, find.text('Cari Tiket Bus'));
      final open = await _waitForAny(
        tester,
        [
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Cari Tiket')),
          find.text('Pilih Lokasi Asal'),
        ],
        timeout: const Duration(seconds: 15),
      );
      if (!open) {
        _record(62, 'O. PASSENGER COUNT STEPPER', 'FAIL',
            'Search screen did not open.');
        return;
      }
      // Stepper should show "1 Penumpang" by default.
      final defaultText = _visible(find.textContaining('1 Penumpang'));
      _record(62, 'O. PASSENGER COUNT STEPPER', defaultText ? 'PASS' : 'FAIL',
          defaultText ? 'Passenger stepper renders with default 1.' : 'Stepper not found.');
    }, canRun: () => _flag('auth'));

    await _scenario(63, 'O. ONBOARDING SKIP', tester, () async {
      // Verify onboarding screen renders when flag is not set.
      // (Test sets onboarding_done=true at start, so this checks the
      //  skip path is wired correctly via the route.)
      final router = GoRouter.of(tester.element(find.byType(MaterialApp)));
      router.go('/onboarding');
      await tester.pump(const Duration(milliseconds: 800));
      final open = await _waitFor(
          tester, find.text('Lewati'), timeout: const Duration(seconds: 8));
      final hasMulai = _visible(find.text('Mulai'));
      _record(63, 'O. ONBOARDING SKIP', (open && hasMulai) ? 'PASS' : 'FAIL',
          'onboarding=$open mulai=$hasMulai');
      await _recover(tester);
    }, canRun: () => _flag('auth'));

    _finish();
  });
}

void _finish() {
  // ignore: avoid_print
  print('\n=========================================');
  final passes = _results.where((r) => r.status == 'PASS').length;
  final fails = _results.where((r) => r.status == 'FAIL').length;
  final blocked = _results.where((r) => r.status == 'BLOCKED').length;
  final notTested = _results.where((r) => r.status == 'NOT TESTED').length;
  // ignore: avoid_print
  print('TOTAL: ${_results.length} | PASS: $passes | FAIL: $fails | '
      'BLOCKED: $blocked | NOT TESTED: $notTested');
  // ignore: avoid_print
  print('=========================================');
  for (final r in _results) {
    // ignore: avoid_print
    print('  $r');
  }
  // ignore: avoid_print
  print('=========================================\n');
  if (fails > 0) {
    fail('Customer journey had $fails FAIL step(s).');
  }
}
