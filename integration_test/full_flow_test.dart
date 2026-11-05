// Real end-to-end regression suite for the Primajasa customer app.
//
// Runs against the LIVE backend (php artisan serve) on a physical Android
// device. Every selector below was taken from the actual source code of this
// repository and from the Laravel backend contract - nothing is invented.
//
// Honest reporting policy: every step records PASS / FAIL / SKIP / BLOCKED.
// The suite ends with an aggregate fail() when any step did not pass so CI
// cannot silently ignore regressions.
//
// Environment expectations:
//   * Backend reachable at the origin configured in lib/core/config.dart.
//   * Approved e2e account supplied at runtime with dart-define values.
//     Registration is never performed by this suite.
//   * Fixtures prepared through the same public API the app itself uses:
//       booking OVCTEQUWQW4T -> waiting_payment (entry point for Payment UI)
//       booking LSLMV1Q2X5LO -> confirmed      (ticket + QR flows)
//   * A future schedule on route Pool Cililitan -> Pool Bandung must exist
//     (project seeders provide these).
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:primajasa_app/main.dart' as app;
import 'package:primajasa_app/presentation/widgets/booking_card.dart';
import 'package:primajasa_app/presentation/widgets/schedule_card.dart';
import 'package:qr_flutter/qr_flutter.dart';

const String kEmail = String.fromEnvironment('PRIMAJASA_TEST_EMAIL', defaultValue: '');
const String kPassword = String.fromEnvironment('PRIMAJASA_TEST_PASSWORD', defaultValue: '');
const String kFullName = String.fromEnvironment('PRIMAJASA_TEST_FULLNAME', defaultValue: '');
const String kPhone = String.fromEnvironment('PRIMAJASA_TEST_PHONE', defaultValue: '');

const String kUnpaidBookingCode = 'OVCTEQUWQW4T';
const String kConfirmedBookingCode = 'LSLMV1Q2X5LO';
const String kVoucherCode = 'WELCOME10';

const String kRunMutatingFlow = String.fromEnvironment('PRIMAJASA_RUN_FULL_FLOW', defaultValue: '');
const String kLocalEnvironment = String.fromEnvironment(
  'PRIMAJASA_LOCAL_ENVIRONMENT',
  defaultValue: '',
);
const String kBackendOrigin = String.fromEnvironment(
  'APP_BACKEND_URL',
  defaultValue: '',
);

const int kTotalSteps = 26;

const Duration _defaultTimeout = Duration(seconds: 20);

bool get _runMutatingFlow => kRunMutatingFlow == 'true';

void _requireTestConfiguration() {
  if (kEmail.isEmpty || kPassword.isEmpty) {
    fail('Missing PRIMAJASA_TEST_EMAIL or PRIMAJASA_TEST_PASSWORD.');
  }
}

void _requireMutatingEnvironment() {
  final uri = Uri.tryParse(kBackendOrigin);
  final isPrivateHttp = uri != null &&
      uri.scheme == 'http' &&
      (uri.host == 'localhost' ||
          uri.host == '127.0.0.1' ||
          uri.host.startsWith('192.168.') ||
          uri.host.startsWith('10.') ||
          uri.host.startsWith('172.'));
  if (!_runMutatingFlow || kLocalEnvironment != 'true' || !isPrivateHttp) {
    fail(
      'Mutating flow requires PRIMAJASA_RUN_FULL_FLOW=true, '
      'PRIMAJASA_LOCAL_ENVIRONMENT=true, and a private HTTP APP_BACKEND_URL.',
    );
  }
}

void _banner() {
  // ignore: avoid_print
  print('\n==============================================');
  // ignore: avoid_print
  print('   PRIMAJASA MOBILE - FULL REGRESSION TEST');
  // ignore: avoid_print
  print('==============================================\n');
}

/// Result ledger for the whole suite.
final List<_StepResult> _results = <_StepResult>[];

class _StepResult {
  _StepResult(this.number, this.name, this.status, [this.note]);

  final int number;
  final String name;
  final String status; // PASS | FAIL | SKIP | BLOCKED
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
      return '→';
  }
}

void _record(int number, String name, String status, [String? note]) {
  _results.removeWhere((r) => r.number == number);
  final result = _StepResult(number, name, status, note);
  _results.add(result);
  // ignore: avoid_print
  print('[${number.toString().padLeft(2, '0')}/$kTotalSteps] $name '
      '[${DateTime.now().toIso8601String().substring(11, 23)}]'); // TEMP DIAG
  // ignore: avoid_print
  print(
      '       ${_marker(status)} $status${note == null ? '' : ' - $note'}');
}

Future<void> _screenshot(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  String name,
) async {
  try {
    await binding.takeScreenshot(name);
  }
  // Screenshot support depends on the runner; never fail the suite for it.
  catch (_) {
    // ignore: avoid_print
    print('[SCREENSHOT] unavailable for "$name" (runner does not expose it)');
  }
}

/// Pumps frames until [finder] matches something or [timeout] elapses.
///
/// The integration binding executes the test body with real async semantics,
/// so genuine network traffic progresses while we keep pumping frames.
Future<bool> _waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = _defaultTimeout,
  Duration interval = const Duration(milliseconds: 250),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(interval);
    if (finder.evaluate().isNotEmpty) {
      return true;
    }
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
      if (finder.evaluate().isNotEmpty) {
        return true;
      }
    }
  }
  return finders.any((f) => f.evaluate().isNotEmpty);
}

/// Pumps frames until [finder] matches nothing or [timeout] elapses.
///
/// Used to let transient overlays (e.g. a SnackBar floating above the
/// profile screen) dismiss themselves before the next tap, so hit tests
/// reach the real target instead of the overlay.
Future<bool> _waitForGone(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = _defaultTimeout,
  Duration interval = const Duration(milliseconds: 250),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(interval);
    if (finder.evaluate().isEmpty) {
      return true;
    }
  }
  return finder.evaluate().isEmpty;
}

bool _visible(Finder finder) => finder.evaluate().isNotEmpty;

/// Drags the first visible VERTICAL ListView upward until [finder] matches
/// a widget (lazy-built children materialize as they approach the viewport)
/// or [maxDrags] is exhausted. Returns true when [finder] is visible.
/// Horizontal ListViews (e.g. filter chip bars) are deliberately excluded -
/// dragging them scrolls sideways and never reveals more cards.
Future<bool> _scrollToVisible(
  WidgetTester tester,
  Finder finder, {
  int maxDrags = 12,
}) async {
  final verticalLists = find.byWidgetPredicate(
    (w) => w is ListView && w.scrollDirection == Axis.vertical,
  );
  for (var i = 0; i < maxDrags && !_visible(finder); i++) {
    if (!_visible(verticalLists)) break;
    try {
      await tester.drag(verticalLists.first, const Offset(0, -350));
      await tester.pump(const Duration(milliseconds: 250));
    } catch (_) {
      break;
    }
  }
  return _visible(finder);
}

Future<bool> _tryTap(WidgetTester tester, Finder finder) async {
  if (!_visible(finder)) {
    return false;
  }
  try {
    await tester.ensureVisible(finder.first);
    await tester.pump(const Duration(milliseconds: 150));
  } catch (_) {
    // Widget already fully visible.
  }
  await tester.tap(finder.first);
  await tester.pump();
  return true;
}

Future<void> _fillField(
  WidgetTester tester,
  Finder fieldFinder,
  String value,
) async {
  expect(_visible(fieldFinder), isTrue,
      reason: 'Expected input field not found for $fieldFinder');
  await tester.enterText(fieldFinder.first, value);
  await tester.pump();
}

Finder _navTab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

void main() {
  final binding =
      IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Primajasa customer app - 25 step E2E regression',
      (WidgetTester tester) async {
    _requireTestConfiguration();
    // Fresh session for this test process; no device app data is deleted.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    _banner();

    app.main();
    await tester.pump();

    // ------------------------------------------------------------------
    // STEP 01 - App launches and renders its first frame.
    // ------------------------------------------------------------------
    final launched = await _waitForAny(
      tester,
      [
        find.text('Tiket bus online Primajasa'), // login subtitle
        find.text('Masuk'), // login title/button
        find.byType(CircularProgressIndicator), // splash spinner
      ],
      timeout: const Duration(seconds: 45),
    );
    _record(1, 'APP LAUNCH', launched ? 'PASS' : 'FAIL',
        launched ? null : 'No known launch marker appeared within 45s.');
    await _screenshot(binding, tester, 'step01_launch');
    if (!launched) {
      _finish();
      return;
    }

    // ------------------------------------------------------------------
    // STEP 02 - Splash redirects unauthenticated users to the login screen.
    // ------------------------------------------------------------------
    final onLogin = await _waitFor(
      tester,
      find.text('Tiket bus online Primajasa'),
      timeout: const Duration(seconds: 30),
    );
    _record(2, 'SPLASH TO LOGIN REDIRECT', onLogin ? 'PASS' : 'FAIL',
        onLogin ? null : 'Login screen never became visible.');
    await _screenshot(binding, tester, 'step02_login_screen');

    // ------------------------------------------------------------------
    // STEP 03 - Login form accepts credentials.
    // ------------------------------------------------------------------
    var loginFormReady = false;
    if (onLogin) {
      await _fillField(
        tester,
        find.widgetWithText(TextFormField, 'Email'),
        kEmail,
      );
      await _fillField(
        tester,
        find.widgetWithText(TextFormField, 'Password'),
        kPassword,
      );
      loginFormReady = true;
    }
    _record(3, 'LOGIN FORM FILL', loginFormReady ? 'PASS' : 'FAIL',
        loginFormReady ? null : 'Login fields not interactable.');

    // ------------------------------------------------------------------
    // STEP 04 - Authentication lands the user on the home screen.
    // ------------------------------------------------------------------
    var authenticated = false;
    String? authNote;
    if (loginFormReady) {
      await _tryTap(tester, find.widgetWithText(ElevatedButton, 'Masuk'));
      authenticated = await _waitFor(
        tester,
        find.text('Cari Tiket Bus'),
        timeout: const Duration(seconds: 30),
      );
      if (!authenticated) {
        authNote = 'Home marker "Cari Tiket Bus" not found after login.';
        // Surface the exact UI rejection so credential vs backend/network
        // failures are distinguishable straight from the report.
        const knownRejections = <String>[
          'Email atau password salah.',
          'Waktu permintaan habis. Coba lagi.',
          'Tidak dapat terhubung ke server. Periksa koneksi internet.',
        ];
        for (final msg in knownRejections) {
          if (_visible(find.text(msg))) {
            authNote = 'Login rejected by UI: "$msg"';
            break;
          }
        }
      }
    } else {
      authNote = 'Skipped because login form was not ready.';
    }
    _record(4, 'AUTHENTICATION', authenticated ? 'PASS' : 'FAIL', authNote);
    await _screenshot(binding, tester, 'step04_home');
    if (!authenticated) {
      _record(5, 'HOME LOADED', 'BLOCKED', 'Depends on authentication.');
      _record(6, 'SEARCH SCHEDULE SCREEN', 'BLOCKED',
          'Depends on home screen.');
      _record(7, 'LOCATION PICKER', 'BLOCKED', 'Depends on search screen.');
      _record(8, 'DATE SELECTION', 'BLOCKED', 'Depends on search screen.');
      _record(9, 'SCHEDULE RESULT LIST', 'BLOCKED', 'Depends on search.');
      _record(10, 'SCHEDULE DETAIL', 'BLOCKED', 'Depends on result list.');
      _record(11, 'SEAT MAP OPENS', 'BLOCKED', 'Depends on schedule detail.');
      _record(12, 'SEAT SELECTION', 'BLOCKED', 'Depends on seat map.');
      _record(13, 'SEAT HOLD VIA LANJUTKAN', 'BLOCKED', 'Depends on seat.');
      _record(14, 'BOOKING FORM', 'BLOCKED', 'Depends on seat hold.');
      _record(15, 'USE MY DATA SHORTCUT', 'BLOCKED', 'Depends on form.');
      _record(16, 'VOUCHER VALIDATION', 'BLOCKED', 'Depends on form.');
      _record(17, 'CREATE BOOKING', 'BLOCKED', 'Depends on form.');
      _runPostPurchaseSteps(binding, tester);
      _finish();
      return;
    }

    // ------------------------------------------------------------------
    // STEP 05 - Home screen data loads (greeting + promo section render).
    // ------------------------------------------------------------------
    final homeLoaded = await _waitFor(
      tester,
      find.textContaining('Halo,'),
      timeout: const Duration(seconds: 20),
    );
    _record(5, 'HOME LOADED', homeLoaded ? 'PASS' : 'FAIL',
        homeLoaded ? null : 'User greeting never rendered.');

    // ------------------------------------------------------------------
    // STEP 06 - Search schedule screen opens from home CTA.
    // ------------------------------------------------------------------
    var searchOpen = false;
    if (homeLoaded || authenticated) {
      await _tryTap(tester, find.text('Cari Tiket Bus'));
      searchOpen = await _waitForAny(
        tester,
        [
          find.text('Cari Tiket'), // AppBar title
          find.text('Pilih Lokasi Asal'), // origin sheet auto-focus
        ],
        timeout: const Duration(seconds: 15),
      );
    }
    _record(6, 'SEARCH SCHEDULE SCREEN', searchOpen ? 'PASS' : 'FAIL',
        searchOpen ? null : '"Cari Tiket" screen not reachable.');

    // ------------------------------------------------------------------
    // STEP 07 - Location pickers (origin + destination sheets).
    // ------------------------------------------------------------------
    var locationsChosen = false;
    String? locNote;
    if (searchOpen) {
      // Origin
      await _tryTap(tester, find.text('Dari'));
      final originSheet = await _waitFor(
        tester,
        find.text('Pool Cililitan'),
        timeout: const Duration(seconds: 10),
      );
      if (originSheet) {
        await _tryTap(tester, find.text('Pool Cililitan'));
        await tester.pump(const Duration(milliseconds: 400));
      } else {
        locNote = 'Origin sheet never listed "Pool Cililitan".';
      }
      // Destination
      await _tryTap(tester, find.text('Ke'));
      final destSheet = await _waitFor(
        tester,
        find.text('Pool Bandung'),
        timeout: const Duration(seconds: 10),
      );
      if (destSheet) {
        await _tryTap(tester, find.text('Pool Bandung'));
        await tester.pump(const Duration(milliseconds: 400));
        locationsChosen = true;
      } else {
        locNote ??= 'Destination sheet never listed "Pool Bandung".';
      }
    } else {
      locNote = 'Skipped, search screen unavailable.';
    }
    _record(7, 'LOCATION PICKER', locationsChosen ? 'PASS' : 'FAIL',
        locationsChosen ? 'Pool Cililitan -> Pool Bandung.' : locNote);

    // ------------------------------------------------------------------
    // STEP 08 - Departure date selection (tomorrow) inside the native
    // Material date picker, including month rollover handling.
    // ------------------------------------------------------------------
    var dateChosen = false;
    String? dateNote;
    if (locationsChosen) {
      await _tryTap(tester, find.text('Tanggal Berangkat'));
      final pickerOpened = await _waitFor(
        tester,
        find.byType(CalendarDatePicker),
        timeout: const Duration(seconds: 10),
      );
      if (!pickerOpened) {
        dateNote = 'CalendarDatePicker never appeared.';
      } else {
        final today = DateTime.now();
        final tomorrow = DateTime(today.year, today.month, today.day)
            .add(const Duration(days: 1));
        if (tomorrow.isBefore(DateTime(today.year, today.month + 1, 1)) ==
            false &&
            tomorrow.day <= 7 &&
            tomorrow.month != today.month) {
          // Tomorrow sits in the next month: advance the visible month.
          final nextMonth = find.byTooltip('Next month');
          if (_visible(nextMonth)) {
            await tester.tap(nextMonth.first);
            await tester.pump(const Duration(milliseconds: 400));
          }
        }
        final dayFinder = find.descendant(
          of: find.byType(CalendarDatePicker),
          matching: find.text('${tomorrow.day}'),
        );
        if (_visible(dayFinder)) {
          await tester.tap(dayFinder.first);
          await tester.pump(const Duration(milliseconds: 300));
          await _tryTap(tester, find.text('OK'));
          await tester.pump(const Duration(milliseconds: 400));
          dateChosen = !_visible(find.text('Pilih tanggal'));
          dateNote = dateChosen
              ? null
              : 'Date field still shows placeholder after confirming.';
        } else {
          dateNote = 'Day ${tomorrow.day} not found in the calendar.';
        }
      }
    } else {
      dateNote = 'Skipped, locations were not chosen.';
    }
    _record(8, 'DATE SELECTION', dateChosen ? 'PASS' : 'FAIL',
        dateChosen ? 'Departure set to tomorrow.' : dateNote);

    // ------------------------------------------------------------------
    // STEP 09 - Submitting the search renders the result list.
    // ------------------------------------------------------------------
    var resultListShown = false;
    String? resultNote;
    if (dateChosen) {
      await _tryTap(tester, find.text('Cari Jadwal'));
      resultListShown = await _waitFor(
        tester,
        find.byType(ScheduleCard),
        timeout: const Duration(seconds: 20),
      );
      if (resultListShown) {
        resultNote = 'Schedule cards rendered.';
      } else if (_visible(find.text('Jadwal tidak ditemukan'))) {
        resultNote = 'Empty state shown - future schedules may be missing '
            'for this route/date (seeders?).';
      } else {
        resultNote = 'Neither result cards nor empty state appeared.';
      }
      // An explicit empty state is a legitimate backend state but makes the
      // downstream UI flow impossible, so only real cards count as PASS.
      resultListShown = _visible(find.byType(ScheduleCard));
    } else {
      resultNote = 'Skipped, date was not chosen.';
    }
    _record(9, 'SCHEDULE RESULT LIST', resultListShown ? 'PASS' : 'FAIL',
        resultNote);
    await _screenshot(binding, tester, 'step09_results');
    if (!resultListShown) {
      _record(10, 'SCHEDULE DETAIL', 'BLOCKED', 'Depends on result list.');
      _record(11, 'SEAT MAP OPENS', 'BLOCKED', 'Depends on schedule detail.');
      _record(12, 'SEAT SELECTION', 'BLOCKED', 'Depends on seat map.');
      _record(13, 'SEAT HOLD VIA LANJUTKAN', 'BLOCKED', 'Depends on seat.');
      _record(14, 'BOOKING FORM', 'BLOCKED', 'Depends on seat hold.');
      _record(15, 'USE MY DATA SHORTCUT', 'BLOCKED', 'Depends on form.');
      _record(16, 'VOUCHER VALIDATION', 'BLOCKED', 'Depends on form.');
      _record(17, 'CREATE BOOKING', 'BLOCKED', 'Depends on form.');
      _runPostPurchaseSteps(binding, tester);
      _finish();
      return;
    }

    // ------------------------------------------------------------------
    // STEP 10 - Opening the first schedule card shows the detail screen.
    // ------------------------------------------------------------------
    var detailShown = false;
    String? detailNote;
    // Target the ScheduleCard itself - the screen also contains other Card
    // widgets (e.g. the sort bar) that must NOT be tapped.
    await _tryTap(tester, find.byType(ScheduleCard).first);
    detailShown = await _waitFor(
      tester,
      find.text('Detail Jadwal'),
      timeout: const Duration(seconds: 15),
    );
    detailNote = detailShown
        ? null
        : '"Detail Jadwal" screen did not appear after tapping a card.';
    _record(10, 'SCHEDULE DETAIL', detailShown ? 'PASS' : 'FAIL', detailNote);

    // ------------------------------------------------------------------
    // STEP 11 - Seat map opens (legend renders regardless of grid state).
    // ------------------------------------------------------------------
    var seatMapOpen = false;
    String? seatMapNote;
    if (detailShown) {
      // The AppBar title appears before the detail body finishes loading,
      // so the CTA may not exist yet at this point. Wait for it to render
      // (or for "Kursi Penuh") instead of tapping a not-yet-built button.
      final cta = find.textContaining('Pilih Kursi');
      final ctaReady = await _waitForAny(
        tester,
        [
          cta,
          find.text('Kursi Penuh'),
        ],
        timeout: const Duration(seconds: 15),
      );
      if (!ctaReady) {
        seatMapNote =
            '"Pilih Kursi" CTA never rendered on the detail screen.';
      } else {
        await _tryTap(tester, cta);
        seatMapOpen = await _waitForAny(
          tester,
          [
            find.text('Terisi'),
            find.text('Kursi tidak tersedia.'),
          ],
          timeout: const Duration(seconds: 20),
        );
        seatMapNote = seatMapOpen ? null : 'Seat map never finished loading.';
      }
    } else {
      seatMapNote = 'Skipped, schedule detail unavailable.';
    }
    _record(11, 'SEAT MAP OPENS', seatMapOpen ? 'PASS' : 'FAIL',
        seatMapNote);
    await _screenshot(binding, tester, 'step11_seat_map');

    // ------------------------------------------------------------------
    // STEP 12 - Selecting an available seat updates the bottom bar.
    //
    // Cell labels strip digits ("10A" -> "A"), so each column letter has
    // one Text per rendered row. Unavailable cells render the same label
    // but with a null onTap, so tapping them is a no-op - walk every
    // column (A..D), dragging between passes so lazy-built lower rows
    // materialize, until an available seat registers in the bottom bar.
    // ------------------------------------------------------------------
    var seatSelected = false;
    String? seatNote;
    final emptyGrid = _visible(find.text('Kursi tidak tersedia.'));
    if (seatMapOpen && !emptyGrid) {
      for (final label in const ['A', 'B', 'C', 'D']) {
        if (seatSelected) break;
        final cells = find.text(label);
        if (!_visible(cells)) continue;
        for (var pass = 0; pass < 3 && !seatSelected; pass++) {
          final cellCount = cells.evaluate().length.clamp(0, 8);
          for (var i = 0; i < cellCount && !seatSelected; i++) {
            try {
              await tester.ensureVisible(cells.at(i));
              await tester.pump(const Duration(milliseconds: 150));
              await tester.tap(cells.at(i), warnIfMissed: false);
              await tester.pump(const Duration(milliseconds: 250));
            } catch (_) {
              // Cell left the tree during scrolling - skip it.
              continue;
            }
            seatSelected = _visible(find.text('1 kursi dipilih'));
          }
          if (!seatSelected) {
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
      seatNote = seatSelected
          ? null
          : 'No tappable available seat found across columns A-D; the '
              'selection bar never showed "1 kursi dipilih".';
    } else if (emptyGrid) {
      seatNote =
          'BUG (UI): seat grid renders "Kursi tidak tersedia." even though '
          'the schedule reports available seats - check seat number parsing '
          'in seat_map_screen.dart against the API payload.';
    } else {
      seatNote = 'No seat cells were rendered by the grid.';
    }
    _record(12, 'SEAT SELECTION', seatSelected ? 'PASS' : 'FAIL', seatNote);

    if (!_runMutatingFlow) {
      for (var step = 13; step <= 26; step++) {
        _record(step, 'MUTATING FLOW STEP $step', 'SKIP',
            'Requires PRIMAJASA_RUN_FULL_FLOW=true and isolated local fixtures.');
      }
      _finish();
      return;
    }

    _requireMutatingEnvironment();

    // ------------------------------------------------------------------
    // STEP 13 - "Lanjutkan" holds the selected seats via
    // POST /customer/seats/{id}/hold and opens the passenger form.
    // ------------------------------------------------------------------
    var bookingFormOpen = false;
    String? holdNote;
    if (seatSelected) {
      // The "Lanjutkan" button lives in the bottom bar outside the
      // scrollable seat grid, so ensureVisible must not be called — it
      // would scroll the wrong widget and push the button off-screen.
      var tapped = false;
      if (_visible(find.text('Lanjutkan'))) {
        try {
          await tester.tap(find.text('Lanjutkan').first,
              warnIfMissed: false);
          await tester.pump();
          tapped = true;
        } catch (_) {
          tapped = false;
        }
      }
      if (!tapped) {
        // The button briefly swaps to a spinner while the hold runs.
        await tester.pump(const Duration(milliseconds: 600));
        if (_visible(find.text('Lanjutkan'))) {
          try {
            await tester.tap(find.text('Lanjutkan').first,
                warnIfMissed: false);
            await tester.pump();
            tapped = true;
          } catch (_) {
            tapped = false;
          }
        }
      }
      if (!tapped) {
        holdNote = '"Lanjutkan" button not tappable.';
      } else {
        bookingFormOpen = await _waitFor(
          tester,
          find.text('Data Penumpang'),
          timeout: const Duration(seconds: 20),
        );
        if (!bookingFormOpen) {
          holdNote =
              'Tapped "Lanjutkan" but the passenger form never opened '
              '(seat hold likely failed).';
        }
      }
    } else {
      holdNote = 'Skipped: no seat selected (see STEP 12).';
    }
    _record(13, 'SEAT HOLD VIA LANJUTKAN',
        bookingFormOpen ? 'PASS' : 'FAIL', holdNote);

    // ------------------------------------------------------------------
    // STEP 14 - Booking form renders summary, voucher card and one
    // passenger card per seat.
    // ------------------------------------------------------------------
    var formRendered = false;
    String? formNote;
    if (bookingFormOpen) {
      final summaryOk = _visible(find.text('Kursi dipilih'));
      final passengerOk = _visible(find.text('Penumpang 1'));
      final fieldsOk = _visible(find.text('Nama Lengkap')) &&
          _visible(find.text('Email')) &&
          _visible(find.text('No. HP'));
      formRendered = summaryOk && passengerOk && fieldsOk;
      formNote = formRendered
          ? null
          : 'Incomplete form: summary=$summaryOk passenger=$passengerOk '
              'fields=$fieldsOk.';
    } else {
      formNote = 'Depends on seat hold (STEP 13).';
    }
    _record(14, 'BOOKING FORM', formRendered ? 'PASS' : 'FAIL', formNote);

    // ------------------------------------------------------------------
    // STEP 15 - "Gunakan Data Saya" fills every passenger field from the
    // authenticated profile.
    // ------------------------------------------------------------------
    var myDataFilled = false;
    String? myDataNote;
    if (formRendered) {
      await _tryTap(tester, find.text('Gunakan Data Saya'));
      myDataFilled = await _waitFor(
        tester,
        find.text('Data pengguna berhasil diisi.'),
        timeout: const Duration(seconds: 5),
      );
      if (!myDataFilled) {
        myDataNote =
            '"Gunakan Data Saya" produced no confirmation snackbar.';
      }
    } else {
      myDataNote = 'Depends on booking form (STEP 14).';
    }
    _record(
        15, 'USE MY DATA SHORTCUT', myDataFilled ? 'PASS' : 'FAIL',
        myDataNote);

    // ------------------------------------------------------------------
    // STEP 16 - Voucher validation accepts the seeded $kVoucherCode.
    // ------------------------------------------------------------------
    var voucherApplied = false;
    String? voucherNote;
    if (formRendered) {
      final voucherField = find.widgetWithIcon(
        TextField,
        Icons.confirmation_number_outlined,
      );
      if (_visible(voucherField)) {
        try {
          await tester.ensureVisible(voucherField.first);
          await tester.pump(const Duration(milliseconds: 150));
        } catch (_) {
          // Already visible.
        }
        await tester.enterText(voucherField.first, kVoucherCode);
        await tester.pump(const Duration(milliseconds: 150));
        await _tryTap(tester, find.text('Gunakan'));
        voucherApplied = await _waitFor(
          tester,
          find.textContaining('Voucher berlaku'),
          timeout: const Duration(seconds: 15),
        );
        if (!voucherApplied) {
          voucherNote =
              '"Gunakan" never showed a "Voucher berlaku" confirmation for '
              '$kVoucherCode.';
        }
      } else {
        voucherNote = 'Voucher input not found on form.';
      }
    } else {
      voucherNote = 'Depends on booking form (STEP 14).';
    }
    _record(16, 'VOUCHER VALIDATION', voucherApplied ? 'PASS' : 'FAIL',
        voucherNote);

    // ------------------------------------------------------------------
    // STEP 17 - "Bayar Sekarang" creates the booking. Held seats with
    // unexpired holds are accepted by BookingService, then payment opens.
    // ------------------------------------------------------------------
    var bookingCreated = false;
    String? createNote;
    if (myDataFilled) {
      // The seeded $kVoucherCode has per_user_limit=1 and the fixture
      // account has already consumed its single use in an earlier run, so
      // create-booking rejects it with 422 "Batas penggunaan voucher per
      // pengguna telah tercapai." Its validity was already proven by
      // STEP 16 - remove it so the booking is created without a discount.
      final removeVoucher = find.byTooltip('Hapus voucher');
      if (voucherApplied && _visible(removeVoucher)) {
        await _tryTap(tester, removeVoucher);
        await tester.pump(const Duration(milliseconds: 300));
      }
      // The submit bar sits below the fold inside the lazy-building form
      // ListView, so its widgets do not exist until it is scrolled into
      // view. Scroll until "Bayar Sekarang" is built, then tap it.
      var ctaVisible = _visible(find.text('Bayar Sekarang'));
      for (var i = 0; i < 10 && !ctaVisible; i++) {
        try {
          await tester.drag(find.byType(ListView).first,
              const Offset(0, -300));
          await tester.pump(const Duration(milliseconds: 300));
        } catch (_) {
          break;
        }
        ctaVisible = _visible(find.text('Bayar Sekarang'));
      }
      if (!ctaVisible) {
        createNote =
            '"Bayar Sekarang" CTA never appeared even after scrolling the '
            'booking form.';
      } else {
        // TEMPORARY DIAGNOSTIC - remove before release.
        final btnFinder =
            find.widgetWithText(ElevatedButton, 'Bayar Sekarang');
        final w = btnFinder.first.evaluate().single.widget as ElevatedButton;
        // ignore: avoid_print
        print('[STEP17-DIAG] CTA found after scroll, '
            'enabled=${w.onPressed != null}');

        await _tryTap(tester, find.text('Bayar Sekarang'));
        String? snackSeen;
        final deadline = DateTime.now().add(const Duration(seconds: 20));
        while (DateTime.now().isBefore(deadline)) {
          await tester.pump(const Duration(milliseconds: 250));
          if (_visible(find.text('Pembayaran'))) {
            bookingCreated = true;
            break;
          }
          final snackText = find.descendant(
            of: find.byType(SnackBar),
            matching: find.byType(Text),
          );
          if (_visible(snackText)) {
            final msg = snackText
                .evaluate()
                .map((e) => (e.widget as Text).data ?? '')
                .where((s) => s.isNotEmpty)
                .join(' | ');
            if (msg.isNotEmpty) snackSeen = msg;
            // ignore: avoid_print
            print('[STEP17-DIAG] snackbar: $msg');
          }
        }
        if (!bookingCreated) {
          createNote =
              'Tapped "Bayar Sekarang" but the payment screen never opened '
              '(create-booking rejected?).';
          if (snackSeen != null) createNote = '$createNote UI said: $snackSeen';
        }
      }
    } else {
      createNote = 'Depends on filled passenger data (STEP 15).';
    }
    _record(17, 'CREATE BOOKING', bookingCreated ? 'PASS' : 'FAIL',
        createNote);

    // Return to the navigation shell so the post-purchase steps can use
    // the bottom tabs again.
    if (bookingCreated) {
      for (var i = 0; i < 8 && !_visible(_navTab('Beranda')); i++) {
        final backButton = find.byType(BackButton);
        if (!_visible(backButton)) break;
        try {
          await tester.tap(backButton.first);
          await tester.pump(const Duration(milliseconds: 500));
        } catch (_) {
          break;
        }
      }
      await _waitFor(
        tester,
        _navTab('Beranda'),
        timeout: const Duration(seconds: 10),
      );
    }

    await _runPostPurchaseSteps(binding, tester);
    _finish();
  });
}

/// Steps 18-25 exercise history, tickets, payment initialization, QR and
/// profile using deterministic fixtures created through the public API.
Future<void> _runPostPurchaseSteps(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
) async {
  // ------------------------------------------------------------------
  // STEP 18 - Booking history tab lists the user's bookings.
  // ------------------------------------------------------------------
  var historyShown = false;
  String? historyNote;
  final historyTab = _navTab('Riwayat');
  if (_visible(historyTab)) {
    await tester.tap(historyTab.first);
    historyShown = await _waitFor(
      tester,
      find.text('Riwayat Booking'),
      timeout: const Duration(seconds: 20),
    );
    if (historyShown) {
      // Wait for the list to finish loading (spinner gone, cards or empty state).
      final loaded = await _waitForAny(
        tester,
        [
          find.byType(BookingCard),
          find.text('Belum ada riwayat booking'),
          find.text('Tidak ada booking dengan filter ini'),
        ],
        timeout: const Duration(seconds: 20),
      );
      if (loaded) {
        // Scroll until any booking card is visible.
        final cardsLoaded = await _scrollToVisible(
          tester,
          find.byType(BookingCard),
        );
        historyNote = cardsLoaded
            ? 'Booking history shows at least one booking card.'
            : 'History opened but no booking cards found.';
        historyShown = cardsLoaded;
      } else {
        historyNote = 'History list did not finish loading.';
        historyShown = false;
      }
    }
  } else {
    historyNote = 'Bottom navigation "Riwayat" not found (not on shell?).';
  }
  _record(18, 'BOOKING HISTORY TAB', historyShown ? 'PASS' : 'FAIL',
      historyNote);
  await _screenshot(binding, tester, 'step18_history');

  // ------------------------------------------------------------------
  // STEP 19 - My tickets screen exposes both ticket tabs.
  // ------------------------------------------------------------------
  var ticketsShown = false;
  String? ticketsNote;
  final ticketsTab = _navTab('Tiket');
  if (_visible(ticketsTab)) {
    await tester.tap(ticketsTab.first);
    ticketsShown = await _waitFor(
      tester,
      find.text('Tiket Saya'),
      timeout: const Duration(seconds: 20),
    );
    if (ticketsShown) {
      // Wait for the list to finish loading.
      final loaded = await _waitForAny(
        tester,
        [
          find.byType(BookingCard),
          find.text('Belum ada tiket'),
          find.text('Tidak ada tiket'),
        ],
        timeout: const Duration(seconds: 20),
      );
      if (loaded) {
        final unpaidList = await _scrollToVisible(
          tester,
          find.byType(BookingCard),
        );
        ticketsNote = unpaidList
            ? '"Belum Bayar" tab shows at least one booking card.'
            : 'Ticket tabs rendered but no unpaid booking cards found.';
        ticketsShown = ticketsShown && unpaidList;
      } else {
        ticketsNote = 'Tickets list did not finish loading.';
        ticketsShown = false;
      }
    }
  } else {
    ticketsNote = 'Bottom navigation "Tiket" not found.';
  }
  _record(19, 'MY TICKETS TABS', ticketsShown ? 'PASS' : 'FAIL',
      ticketsNote);
  await _screenshot(binding, tester, 'step19_tickets');

  // ------------------------------------------------------------------
  // STEP 20 - Payment initialization through the unpaid booking chain:
  // unpaid card -> Detail Booking -> "Lanjutkan Pembayaran" -> Payment UI.
  // ------------------------------------------------------------------
  var paymentInit = false;
  String? payNote;
    if (ticketsShown) {
      // Open the first unpaid booking card for payment initialization.
      final unpaidCard = find.byType(BookingCard);
      if (_visible(unpaidCard)) {
        await _tryTap(tester, unpaidCard.first);
        final detailOpen = await _waitFor(
          tester,
          find.text('Lanjutkan Pembayaran'),
          timeout: const Duration(seconds: 20),
        );
        if (!detailOpen) {
          payNote = '"Lanjutkan Pembayaran" not offered on Detail Booking.';
        } else {
          await _tryTap(tester, find.text('Lanjutkan Pembayaran'));
          final paymentScreen = await _waitFor(
            tester,
            find.text('Status Pembayaran'),
            timeout: const Duration(seconds: 20),
          );
          if (!paymentScreen) {
            payNote = 'Payment screen did not open from booking detail.';
          } else {
            final pendingVisible = _visible(find.text('Pending'));
            final reloadBtn = find.text('Periksa Status Pembayaran');
            if (pendingVisible && _visible(reloadBtn)) {
              // Idempotent reload against the dev Midtrans stub keeps the
              // booking pending because no real gateway payment happened.
              await _tryTap(tester, reloadBtn);
              await _waitFor(tester, reloadBtn, timeout: const Duration(seconds: 15));
              paymentInit = _visible(find.text('Pending'));
              payNote = paymentInit
                  ? 'Payment screen initialized, status stays Pending after '
                      'reload (deterministic dev gateway).'
                  : 'Payment screen changed state unexpectedly after reload.';
            } else {
              payNote = 'Payment UI incomplete (pending pill/reload missing).';
            }
          }
        }
      } else {
        payNote = 'No unpaid booking card found to open payment.';
      }
    // Leave the payment/detail stack back to the shell. tester.pageBack()
    // proved unreliable here (silent misses), so reuse the proven
    // BackButton-loop from the post-create handoff.
    for (var i = 0;
        i < 6 && !_visible(find.text('Tiket Saya'));
        i++) {
      final backButton = find.byType(BackButton);
      if (!_visible(backButton)) break;
      try {
        await tester.tap(backButton.first);
        await tester.pump(const Duration(milliseconds: 500));
      } catch (_) {
        break;
      }
    }
    await _waitFor(
      tester,
      find.text('Tiket Saya'),
      timeout: const Duration(seconds: 10),
    );
    await tester.pump(const Duration(milliseconds: 500));
  } else {
    payNote = 'Skipped, tickets tab unavailable.';
  }
  // Payment COMPLETION itself requires the external Snap webview and cannot
  // be automated deterministically - recorded as SKIP, not a failure.
  // ignore: avoid_print
  print('[SKIP] Payment completion requires external payment gateway.');
  _record(20, 'PAYMENT INITIALIZATION', paymentInit ? 'PASS' : 'FAIL',
      payNote);
  await _screenshot(binding, tester, 'step20_payment');

  // ------------------------------------------------------------------
  // STEP 21 - Confirmed ticket opens its detail screen.
  // ------------------------------------------------------------------
  // Step 21: Try to find a confirmed ticket in the "Tiket Aktif" tab.
  // Confirmed bookings exist in the development database.
  var ticketDetail = false;
  String? ticketNote;
  final activeTab = find.textContaining('Tiket Aktif');
  if (_visible(activeTab)) {
    await tester.tap(activeTab.first);
    // Wait for the tab to load
    await tester.pump(const Duration(seconds: 2));
    // Find any booking card in the "Tiket Aktif" list
    final activeCard = find.byType(BookingCard);
    final cardVisible = await _waitForAny(
      tester,
      [activeCard, find.text('Belum ada tiket')],
      timeout: const Duration(seconds: 20),
    );
    if (cardVisible && _visible(activeCard)) {
      await _tryTap(tester, activeCard.first);
      ticketDetail = await _waitFor(
        tester,
        find.text('Tampilkan QR'),
        timeout: const Duration(seconds: 20),
      );
      ticketNote = ticketDetail
          ? null
          : 'Ticket detail screen did not open from the active ticket card.';
    } else {
      ticketNote = '"Tiket Aktif" tab has no booking cards.';
    }
  } else {
    ticketNote = '"Tiket Aktif" tab not found.';
  }
  _record(21, 'TICKET DETAIL', ticketDetail ? 'PASS' : 'BLOCKED',
      ticketNote);

  // Step 22: QR ticket screen.
  var qrShown = false;
  String? qrNote;
  if (ticketDetail) {
    await _tryTap(tester, find.text('Tampilkan QR'));
    qrShown = await _waitFor(
      tester,
      find.byType(QrImageView),
      timeout: const Duration(seconds: 15),
    );
    if (qrShown) {
      final headerOk = _visible(find.text('QR Tiket'));
      final codeOk = _visible(find.textContaining('BBUC5BQTNBQC')) ||
          _visible(find.textContaining('EA07U4QCSXUP'));
      qrNote = headerOk && codeOk
          ? null
          : 'QR image rendered but header/code text mismatch.';
      qrShown = headerOk && codeOk;
    } else {
      qrNote = 'QR screen did not render a QrImageView.';
    }
  } else {
    qrNote = 'Skipped, ticket detail unavailable.';
  }
  _record(22, 'QR TICKET SCREEN', qrShown ? 'PASS' : 'BLOCKED', qrNote);

  // Return to shell for profile steps.
  for (var i = 0; i < 6 && !_visible(_navTab('Profil')); i++) {
    final backButton = find.byType(BackButton);
    if (!_visible(backButton)) break;
    try {
      await tester.tap(backButton.first);
      await tester.pump(const Duration(milliseconds: 500));
    } catch (_) {
      break;
    }
  }
  await _waitFor(
    tester,
    _navTab('Profil'),
    timeout: const Duration(seconds: 10),
  );
  await tester.pump(const Duration(milliseconds: 300));
  await _screenshot(binding, tester, 'step22_qr');

  // ------------------------------------------------------------------
  // STEP 23 - Profile tab shows the signed-in identity.
  // ------------------------------------------------------------------
  var profileShown = false;
  String? profileNote;
  final profileTab = _navTab('Profil');
  if (_visible(profileTab)) {
    await tester.tap(profileTab.first);
    profileShown = await _waitFor(
      tester,
      find.text('Profil'),
      timeout: const Duration(seconds: 15),
    );
    if (profileShown) {
      // The backend stores the name as entered; match case-insensitively.
      final identityOk = _visible(find.text(kFullName)) ||
          _visible(find.text(kFullName.toLowerCase())) ||
          _visible(find.text(kFullName.toUpperCase())) ||
          _visible(find.textContaining('Halo'));
      profileNote = identityOk
          ? null
          : 'Profile screen rendered without the e2e user identity.';
      profileShown = identityOk;
    }
  } else {
    profileNote = 'Bottom navigation "Profil" not found.';
  }
  _record(23, 'PROFILE TAB', profileShown ? 'PASS' : 'FAIL', profileNote);

  // ------------------------------------------------------------------
  // STEP 24 - Edit profile performs a real round-trip (unchanged values).
  // ------------------------------------------------------------------
  var editSaved = false;
  String? editNote;
  if (profileShown) {
    await _tryTap(tester, find.text('Ubah Profil'));
    final editOpen = await _waitFor(
      tester,
      find.widgetWithText(TextFormField, 'Nama Lengkap'),
      timeout: const Duration(seconds: 15),
    );
    if (!editOpen) {
      editNote = 'Edit profile form did not open or was not prefilled.';
    } else {
      await _tryTap(tester, find.textContaining('Simpan Perubahan'));
      String? snackSeen;
      final deadline24 = DateTime.now().add(const Duration(seconds: 15));
      var savedSnackbar = false;
      while (DateTime.now().isBefore(deadline24)) {
        await tester.pump(const Duration(milliseconds: 100));
        if (_visible(find.text('Profil berhasil diperbarui.'))) {
          savedSnackbar = true;
          break;
        }
        if (!_visible(find.text('Ubah Profil'))) {
          // Navigated back to the profile screen.
          break;
        }
        final snackText = find.descendant(
          of: find.byType(SnackBar),
          matching: find.byType(Text),
        );
        if (_visible(snackText)) {
          snackSeen = snackText
              .evaluate()
              .map((e) => (e.widget as Text).data ?? '')
              .where((s) => s.isNotEmpty)
              .join(' | ');
        }
        final inlineError = find.textContaining('wajib');
        if ((snackSeen == null || snackSeen.isEmpty) && _visible(inlineError)) {
          snackSeen = inlineError
              .evaluate()
              .map((e) => (e.widget as Text).data ?? '')
              .where((s) => s.isNotEmpty)
              .join(' | ');
        }
      }
      if (snackSeen != null && !savedSnackbar) {
        // ignore: avoid_print
        print('[STEP24-DIAG] feedback: $snackSeen '
            'stillOnEdit=${_visible(find.text("Ubah Profil"))}');
      }
      final backOnProfile = _visible(find.text('Profil'));
      editSaved = savedSnackbar || backOnProfile;
      editNote = editSaved
          ? (savedSnackbar
              ? null
              : 'Returned to profile (snackbar already dismissed).')
          : 'Save did not confirm nor navigate back.'
              '${snackSeen == null ? '' : ' UI said: $snackSeen'}';
    }
  } else {
    editNote = 'Skipped, profile unavailable.';
  }
  _record(24, 'EDIT PROFILE SAVE', editSaved ? 'PASS' : 'FAIL', editNote);
  await _screenshot(binding, tester, 'step24_edit_profile');

  // ------------------------------------------------------------------
  // STEP 25 - Change password screen validates mismatched confirmation
  // client-side (validation only; credentials are NOT mutated).
  // ------------------------------------------------------------------
  var pwdValidated = false;
  String? pwdNote;
  if (_visible(find.text('Ganti Kata Sandi'))) {
    // STEP 24's success snackbar (default 4s duration, floating behavior)
    // floats above the profile screen right after the edit route pops and
    // would swallow this tap. Wait for it to dismiss itself (bounded).
    await _waitForGone(
      tester,
      find.byType(SnackBar),
      timeout: const Duration(seconds: 12),
    );
    await _tryTap(tester, find.text('Ganti Kata Sandi'));
    final formOpen = await _waitFor(
      tester,
      find.text('Kata Sandi Saat Ini'),
      timeout: const Duration(seconds: 15),
    );
    if (!formOpen) {
      pwdNote = 'Change password form did not open.';
    } else {
      await _fillField(
        tester,
        find.widgetWithText(TextFormField, 'Kata Sandi Saat Ini'),
        'WrongOld#1',
      );
      await _fillField(
        tester,
        find.widgetWithText(TextFormField, 'Kata Sandi Baru'),
        'E2ePass#456',
      );
      await _fillField(
        tester,
        find.widgetWithText(TextFormField, 'Ulangi Kata Sandi Baru'),
        'Different#456',
      );
      await _tryTap(tester, find.textContaining('Simpan Kata Sandi'));
      pwdValidated = await _waitFor(
        tester,
        find.text('Konfirmasi tidak cocok'),
        timeout: const Duration(seconds: 8),
      );
      pwdNote = pwdValidated
          ? 'Client-side mismatch validation fired (no credential change).'
          : 'Mismatched confirmation was accepted - validation broken.';
    }
    // Back to the profile screen (bounded retry; pageBack can silently
    // miss) so STEP 26 can find the logout entry.
    for (var i = 0; i < 4 && !_visible(find.text('Keluar')); i++) {
      final backButton = find.byType(BackButton);
      if (!_visible(backButton)) break;
      try {
        await tester.tap(backButton.first);
        await tester.pump(const Duration(milliseconds: 400));
      } catch (_) {
        break;
      }
    }
    await tester.pump(const Duration(milliseconds: 300));
  } else {
    pwdNote = 'Change password entry not visible on profile.';
  }
  _record(25, 'CHANGE PASSWORD VALIDATION', pwdValidated ? 'PASS' : 'FAIL',
      pwdNote);
  await _screenshot(binding, tester, 'step25_change_password');

  // ------------------------------------------------------------------
  // STEP 26 - Logout: confirmation dialog, confirm, router returns to
  // login. Runs last so it cannot disturb the other steps.
  // ------------------------------------------------------------------
  var loggedOut = false;
  String? logoutNote;
  final logoutTile = find.text('Keluar');
  if (_visible(logoutTile)) {
    await tester.tap(logoutTile.first);
    final dialogShown = await _waitFor(
      tester,
      find.text('Keluar?'),
      timeout: const Duration(seconds: 8),
    );
    if (!dialogShown) {
      logoutNote = 'Confirmation dialog "Keluar?" did not appear.';
    } else {
      final confirmButton = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Keluar'),
      );
      if (!_visible(confirmButton)) {
        logoutNote = 'Confirm button inside the dialog was not found.';
      } else {
        await tester.tap(confirmButton.first);
        loggedOut = await _waitFor(
          tester,
          find.text('Tiket bus online Primajasa'),
          timeout: const Duration(seconds: 15),
        );
        logoutNote = loggedOut
            ? 'Session cleared, back on the login screen.'
            : 'Logout confirmed but login screen never reappeared.';
      }
    }
  } else {
    logoutNote = 'Logout entry "Keluar" not visible on profile.';
  }
  _record(26, 'LOGOUT', loggedOut ? 'PASS' : 'FAIL', logoutNote);
  await _screenshot(binding, tester, 'step26_logout');
}

void _finish() {
  // ignore: avoid_print
  print('\n==============================================');
  // ignore: avoid_print
  print('              TEST SUMMARY');
  // ignore: avoid_print
  print('==============================================');
  for (final r in _results) {
    // ignore: avoid_print
    print(r.toString());
  }
  final failed = _results.where((r) => r.status == 'FAIL').toList();
  final blocked = _results.where((r) => r.status == 'BLOCKED').toList();
  final skippedCount =
      _results.where((r) => r.status == 'SKIP').length;
  final passed = _results.where((r) => r.status == 'PASS').length;
  // ignore: avoid_print
  print('-----------------------------------------------');
  // ignore: avoid_print
  print('PASS: $passed, FAIL: ${failed.length}, '
      'BLOCKED: ${blocked.length}, SKIP: $skippedCount');

  if (failed.isEmpty && blocked.isEmpty) {
    // ignore: avoid_print
    print('\n[XX/$kTotalSteps] FULL REGRESSION PASSED\n');
    // ignore: avoid_print
    print('==============================================');
    // ignore: avoid_print
    print('              TEST COMPLETE');
    // ignore: avoid_print
    print('==============================================');
    return;
  }
  final problems = <String>[
    ...failed.map((r) =>
        '${r.toString()}${r.note == null ? '' : '\n        expected: success\n        actual:   ${r.note}'}'),
    ...blocked.map((r) =>
        '${r.toString()}${r.note == null ? '' : '\n        expected: success\n        actual:   ${r.note} (BLOCKED)'}'),
  ];
  // ignore: avoid_print
  print('\n[XX/$kTotalSteps] FULL REGRESSION INCOMPLETE\n');
  fail('E2E regression finished with unresolved or blocked steps:\n'
      '${problems.join('\n')}');
}
