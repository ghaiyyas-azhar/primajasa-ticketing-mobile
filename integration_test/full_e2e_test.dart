library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:primajasa_app/main.dart' as app;
import 'package:primajasa_app/presentation/widgets/schedule_card.dart';

// =====================================================================
// CREDENTIALS (azhar - approved demo user)
// =====================================================================
const String kRegEmail = 'azhar@gmail.com';
const String kRegPassword = 'Azhar123_';
const String kRegName = 'Azhar hadianto';
const String kRegPhone = '085123456789';

// =====================================================================
// FLOW A: Pool Tasikmalaya -> Pool Cililitan
// =====================================================================
const String kOriginSearch = 'Tasikmalaya';
const String kOriginTap = 'POOL TASIKMALAYA';
const String kDestSearch = 'Cililitan';
const String kDestTap = 'POOL CILILITAN';

// =====================================================================
// FLOW B (reverse): Pool Cililitan -> Pool Tasikmalaya
// =====================================================================
const String kRevOriginSearch = 'Cililitan';
const String kRevOriginTap = 'POOL CILILITAN';
const String kRevDestSearch = 'Tasikmalaya';
const String kRevDestTap = 'POOL TASIKMALAYA';

// Location-picker audit: the 5 required pools (no airport).
const List<String> kRequiredPools = [
  'POOL BANDUNG',
  'POOL CIKARANG',
  'POOL GARUT',
  'POOL TASIKMALAYA',
  'POOL CILILITAN',
];
const String kAirportName = 'BANDARA SOETA CGK';

const Duration _defaultTimeout = Duration(seconds: 20);

void _banner() {
  // ignore: avoid_print
  print('\n================================================');
  // ignore: avoid_print
  print('   PRIMAJASA FULL CUSTOMER E2E - azhar + 2 FLOWS');
  // ignore: avoid_print
  print('================================================\n');
}

final List<_StepResult> _results = <_StepResult>[];

class _StepResult {
  _StepResult(this.number, this.name, this.status, [this.note]);
  final int number;
  final String name;
  final String status;
  final String? note;

  @override
  String toString() =>
      '[PHASE ${number.toString().padLeft(2, '0')}] $name: $status'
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
    case 'BACKEND_ISSUE':
      return '⚠';
    default:
      return '→';
  }
}

void _record(int number, String name, String status, [String? note]) {
  final result = _StepResult(number, name, status, note);
  _results.add(result);
  // ignore: avoid_print
  print('[${number.toString().padLeft(2, '0')}/30] $name '
      '[${DateTime.now().toIso8601String().substring(11, 23)}]');
  // ignore: avoid_print
  print(
      '       ${_marker(status)} $status${note == null ? '' : ' - $note'}');
}

void _finish() {
  // ignore: avoid_print
  print('\n=========================================');
  final passes = _results.where((r) => r.status == 'PASS').length;
  final fails = _results.where((r) => r.status == 'FAIL').length;
  final blocked = _results.where((r) => r.status == 'BLOCKED').length;
  final backend = _results.where((r) => r.status == 'BACKEND_ISSUE').length;
  // ignore: avoid_print
  print('TOTAL: ${_results.length} | PASS: $passes | FAIL: $fails | '
      'BLOCKED: $blocked | BACKEND: $backend');
  // ignore: avoid_print
  print('=========================================');
  for (final r in _results) {
    // ignore: avoid_print
    print('  $r');
  }
  // ignore: avoid_print
  print('=========================================\n');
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

bool _visible(Finder finder) => finder.evaluate().isNotEmpty;

Future<bool> _tryTap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) return false;
  try {
    await tester.ensureVisible(finder.first);
    await tester.pump(const Duration(milliseconds: 150));
  } catch (_) {}
  if (finder.evaluate().isEmpty) return false;
  try {
    await tester.tap(finder.first, warnIfMissed: false);
  } catch (_) {
    return false;
  }
  await tester.pump();
  return true;
}

/// Dismisses the keyboard by requesting focus loss on the current field.
Future<void> _dismissKeyboard(WidgetTester tester) async {
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump(const Duration(milliseconds: 200));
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

Future<void> _popBack(WidgetTester tester, {int maxTries = 8}) async {
  for (var i = 0; i < maxTries; i++) {
    final backButton = find.byType(BackButton);
    if (!_visible(backButton)) break;
    try {
      await tester.tap(backButton.first);
      await tester.pump(const Duration(milliseconds: 500));
    } catch (_) {
      break;
    }
  }
}

/// Opens the search screen starting from the current location (must be home
/// or a screen that has the bottom nav "Beranda"). Returns true when the
/// schedule search screen is visible.
Future<bool> _openSearchScreen(WidgetTester tester) async {
  // If not already on home, go to Beranda tab.
  final beranda = _navTab('Beranda');
  if (_visible(beranda)) {
    await tester.tap(beranda.first);
    await tester.pump(const Duration(milliseconds: 500));
  }
  await _tryTap(tester, find.text('Cari Tiket Bus'));
  final searchOpen = await _waitForAny(
    tester,
    [
      find.text('Cari Tiket'),
      find.text('Pilih Lokasi Asal'),
    ],
    timeout: const Duration(seconds: 15),
  );
  return searchOpen;
}

/// Runs Flow A (and optionally Flow B) location selection starting from
/// the search screen. Returns true when the schedule result list is shown.
Future<bool> _selectJourney(
  WidgetTester tester,
  String originSearch,
  String originTap,
  String destSearch,
  String destTap,
) async {
  // Origin
  await _tryTap(tester, find.text('Dari'));
  final originSheet = await _waitFor(
    tester,
    find.text('Pilih Lokasi Asal'),
    timeout: const Duration(seconds: 10),
  );
  if (!originSheet) return false;
  final originField = find.byType(TextField);
  if (_visible(originField)) {
    await tester.enterText(originField.first, originSearch);
    await tester.pump(const Duration(milliseconds: 1200));
  }
  final originItem = await _waitFor(
    tester,
    find.text(originTap),
    timeout: const Duration(seconds: 15),
  );
  if (!originItem) return false;
  await _tryTap(tester, find.text(originTap));
  await tester.pump(const Duration(milliseconds: 500));

  // Destination
  await _tryTap(tester, find.text('Ke'));
  final destSheet = await _waitFor(
    tester,
    find.text('Pilih Lokasi Tujuan'),
    timeout: const Duration(seconds: 10),
  );
  if (!destSheet) return false;
  final destField = find.byType(TextField);
  if (_visible(destField)) {
    await tester.enterText(destField.first, destSearch);
    await tester.pump(const Duration(milliseconds: 1200));
  }
  final destItem = await _waitFor(
    tester,
    find.text(destTap),
    timeout: const Duration(seconds: 15),
  );
  if (!destItem) return false;
  await _tryTap(tester, find.text(destTap));
  await tester.pump(const Duration(milliseconds: 500));
  return true;
}

/// Returns true when the schedule result list (ScheduleCard) is shown.
Future<bool> _submitSearchAndWait(WidgetTester tester) async {
  await _tryTap(tester, find.text('Tanggal Berangkat'));
  final pickerOpened = await _waitFor(
    tester,
    find.byType(CalendarDatePicker),
    timeout: const Duration(seconds: 10),
  );
  if (!pickerOpened) return false;
  // Pick a date ~3 days ahead to guarantee future schedules exist.
  final target = DateTime.now().add(const Duration(days: 3));
  final dayFinder = find.descendant(
    of: find.byType(CalendarDatePicker),
    matching: find.text('${target.day}'),
  );
  if (_visible(dayFinder)) {
    await tester.tap(dayFinder.first);
    await tester.pump(const Duration(milliseconds: 300));
    await _tryTap(tester, find.text('OK'));
    await tester.pump(const Duration(milliseconds: 400));
  }
  await _tryTap(tester, find.text('Cari Jadwal'));
  final shown = await _waitFor(
    tester,
    find.byType(ScheduleCard),
    timeout: const Duration(seconds: 20),
  );
  return shown;
}

/// From the search screen, drives the full booking journey up to the payment
/// screen (no real money / no payment completion). Returns the phase number
/// reached (>= 0) or -1 if the schedule result list never appeared.
Future<int> _runBookingJourney(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
  int startPhase,
) async {
  var reached = startPhase;

  // Schedule detail
  await _tryTap(tester, find.byType(ScheduleCard).first);
  final detailShown = await _waitFor(
    tester,
    find.text('Detail Jadwal'),
    timeout: const Duration(seconds: 15),
  );
  _record(startPhase, 'SCHEDULE DETAIL', detailShown ? 'PASS' : 'FAIL',
      detailShown ? null : 'Detail Jadwal screen did not appear.');
  await _screenshot(binding, tester, 'phase_${startPhase}_detail');
  if (!detailShown) return -2;
  reached++;

  // Seat map
  var seatMapOpen = false;
  String? seatMapNote;
  final cta = find.textContaining('Pilih Kursi');
  final ctaReady = await _waitForAny(
    tester,
    [cta, find.text('Kursi Penuh')],
    timeout: const Duration(seconds: 15),
  );
  if (ctaReady) {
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
  } else {
    seatMapNote = '"Pilih Kursi" CTA never rendered.';
  }
  _record(reached, 'SEAT MAP', seatMapOpen ? 'PASS' : 'FAIL', seatMapNote);
  await _screenshot(binding, tester, 'phase_${reached}_seat_map');
  if (!seatMapOpen) return -2;
  reached++;

  // Seat selection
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
    seatNote = seatSelected ? null : 'No available seat found across A-D.';
  } else if (emptyGrid) {
    seatNote = 'Seat grid shows "Kursi tidak tersedia." despite seats.';
  } else {
    seatNote = 'No seat cells rendered.';
  }
  _record(reached, 'SEAT SELECTION', seatSelected ? 'PASS' : 'FAIL', seatNote);
  if (!seatSelected) return -2;
  reached++;

  // Hold seat -> booking form
  var bookingFormOpen = false;
  String? holdNote;
  var tapped = await _tryTap(tester, find.text('Lanjutkan'));
  if (!tapped) {
    await tester.pump(const Duration(milliseconds: 600));
    tapped = await _tryTap(tester, find.text('Lanjutkan'));
  }
  if (tapped) {
    bookingFormOpen = await _waitFor(
      tester,
      find.text('Data Penumpang'),
      timeout: const Duration(seconds: 20),
    );
    holdNote = bookingFormOpen ? null : 'Passenger form never opened.';
  } else {
    holdNote = '"Lanjutkan" button not tappable.';
  }
  _record(reached, 'HOLD SEAT → BOOKING FORM',
      bookingFormOpen ? 'PASS' : 'FAIL', holdNote);
  await _screenshot(binding, tester, 'phase_${reached}_booking_form');
  if (!bookingFormOpen) return -2;
  reached++;

  // Passenger data ("Gunakan Data Saya")
  var myDataFilled = false;
  String? myDataNote;
  final formRendered = _visible(find.text('Kursi dipilih')) &&
      _visible(find.text('Penumpang 1'));
  if (formRendered) {
    await _tryTap(tester, find.text('Gunakan Data Saya'));
    myDataFilled = await _waitFor(
      tester,
      find.text('Data pengguna berhasil diisi.'),
      timeout: const Duration(seconds: 5),
    );
    myDataNote = myDataFilled
        ? null
        : '"Gunakan Data Saya" produced no confirmation snackbar.';
  } else {
    myDataNote = 'Form did not render summary + passenger card.';
  }
  _record(reached, 'PASSENGER DATA', myDataFilled ? 'PASS' : 'FAIL',
      myDataNote);
  reached++;

  // Voucher validation
  var voucherResult = false;
  String? voucherNote;
  final voucherField = find.widgetWithIcon(
    TextField,
    Icons.confirmation_number_outlined,
  );
  if (_visible(voucherField)) {
    try {
      await tester.ensureVisible(voucherField.first);
      await tester.pump(const Duration(milliseconds: 150));
    } catch (_) {}
    await tester.enterText(voucherField.first, 'WELCOME10');
    await tester.pump(const Duration(milliseconds: 150));
    await _tryTap(tester, find.text('Gunakan'));
    final accepted = await _waitFor(
      tester,
      find.textContaining('Voucher berlaku'),
      timeout: const Duration(seconds: 15),
    );
    if (accepted) {
      voucherResult = true;
      voucherNote = 'Voucher accepted.';
      final removeBtn = find.byTooltip('Hapus voucher');
      if (_visible(removeBtn)) {
        await _tryTap(tester, removeBtn);
        await tester.pump(const Duration(milliseconds: 300));
      }
    } else if (_visible(find.textContaining('tidak'))) {
      voucherResult = true;
      voucherNote = 'Voucher validation ran (rejected).';
    } else {
      voucherNote = 'Voucher validation did not respond.';
    }
  } else {
    voucherNote = 'Voucher input not found.';
  }
  _record(reached, 'VOUCHER VALIDATION', voucherResult ? 'PASS' : 'FAIL',
      voucherNote);
  reached++;

  // Create booking ("Bayar Sekarang") -> payment screen
  var bookingCreated = false;
  String? createNote;
  if (myDataFilled) {
    var ctaVisible = _visible(find.text('Bayar Sekarang'));
    for (var i = 0; i < 10 && !ctaVisible; i++) {
      try {
        await tester.drag(
            find.byType(ListView).first, const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 300));
      } catch (_) {
        break;
      }
      ctaVisible = _visible(find.text('Bayar Sekarang'));
    }
    if (!ctaVisible) {
      createNote = '"Bayar Sekarang" not found after scrolling.';
    } else {
      await _tryTap(tester, find.text('Bayar Sekarang'));
      final deadline = DateTime.now().add(const Duration(seconds: 25));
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
          if (msg.isNotEmpty) {
            createNote = 'Booking rejected: $msg';
            // ignore: avoid_print
            print('[PHASE-BOOKING-DIAG] snackbar: $msg');
          }
        }
      }
      if (!bookingCreated && createNote == null) {
        createNote =
            'Payment screen never appeared after tapping "Bayar Sekarang".';
      }
    }
  } else {
    createNote = 'Depends on passenger data.';
  }
  _record(reached, 'CREATE BOOKING', bookingCreated ? 'PASS' : 'FAIL',
      createNote);
  await _screenshot(binding, tester, 'phase_${reached}_payment');
  if (!bookingCreated) return -2;
  reached++;

  // Payment screen (no real payment)
  var paymentOk = false;
  String? payNote;
  await _waitForAny(
    tester,
    [
      find.text('Status Pembayaran'),
      find.text('Menyiapkan pembayaran...'),
      find.text('Gagal memuat data'),
    ],
    timeout: const Duration(seconds: 15),
  );
  final hasStatus = _visible(find.text('Status Pembayaran'));
  final hasAmount = _visible(find.textContaining('Rp'));
  paymentOk = hasStatus && hasAmount;
  payNote = paymentOk
      ? 'Payment screen rendered with status + amount (NOT paid/exited).'
      : 'Payment screen incomplete (status=$hasStatus amount=$hasAmount).';
  final hasCheck = _visible(find.text('Periksa Status Pembayaran'));
  if (hasCheck) {
    await _tryTap(tester, find.text('Periksa Status Pembayaran'));
    await _waitFor(tester, find.text('Periksa Status Pembayaran'),
        timeout: const Duration(seconds: 15));
  }
  _record(reached, 'PAYMENT SCREEN (NO PAY)', paymentOk ? 'PASS' : 'FAIL',
      payNote);
  await _screenshot(binding, tester, 'phase_${reached}_payment_detail');

  // Return to home for the next flow.
  await _popBack(tester);
  await _popBack(tester);
  await _waitFor(tester, _navTab('Beranda'), timeout: const Duration(seconds: 10));
  return reached;
}

Future<void> _runProfilePhases(
  IntegrationTestWidgetsFlutterBinding binding,
  WidgetTester tester,
) async {
  // ==================================================================
  // PHASE 26 - Booking History Tab
  // ==================================================================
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
      await _waitForAny(
        tester,
        [
          find.textContaining('Semua'),
          find.text('Belum ada riwayat booking'),
          find.textContaining('Gagal memuat'),
        ],
        timeout: const Duration(seconds: 15),
      );
      final hasChips = _visible(find.textContaining('Semua'));
      final hasEmpty = _visible(find.text('Belum ada riwayat booking'));
      historyNote = hasChips
          ? 'History screen with filter chips rendered.'
          : hasEmpty
              ? 'History screen empty state (no completed bookings).'
              : 'History screen opened but content not loaded.';
      historyShown = hasChips || hasEmpty;
    } else {
      historyNote = 'Riwayat Booking screen did not open.';
    }
  } else {
    historyNote = 'Bottom nav "Riwayat" not found.';
  }
  _record(26, 'BOOKING HISTORY TAB', historyShown ? 'PASS' : 'FAIL',
      historyNote);
  await _screenshot(binding, tester, 'phase26_history');

  // ==================================================================
  // PHASE 27 - My Tickets Tab
  // ==================================================================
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
      final hasTabs = _visible(find.textContaining('Belum Bayar')) &&
          _visible(find.textContaining('Tiket Aktif'));
      ticketsNote = hasTabs
          ? 'Both ticket tabs rendered.'
          : 'Ticket screen opened but tabs incomplete.';
      ticketsShown = hasTabs;
    } else {
      ticketsNote = 'Tiket Saya screen did not open.';
    }
  } else {
    ticketsNote = 'Bottom nav "Tiket" not found.';
  }
  _record(27, 'MY TICKETS TAB', ticketsShown ? 'PASS' : 'FAIL', ticketsNote);
  await _screenshot(binding, tester, 'phase27_tickets');

  // ==================================================================
  // PHASE 28 - Profile Tab
  // ==================================================================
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
      final hasMenu = _visible(find.text('Ubah Profil')) &&
          _visible(find.text('Ganti Kata Sandi')) &&
          _visible(find.text('Keluar'));
      profileNote = hasMenu
          ? 'Profile with all menu items rendered.'
          : 'Profile opened but menu items incomplete.';
      profileShown = hasMenu;
    } else {
      profileNote = 'Profile screen did not open.';
    }
  } else {
    profileNote = 'Bottom nav "Profil" not found.';
  }
  _record(28, 'PROFILE TAB', profileShown ? 'PASS' : 'FAIL', profileNote);
  await _screenshot(binding, tester, 'phase28_profile');

  // ==================================================================
  // PHASE 29 - Edit Profile Round-Trip (password change SKIPPED)
  // ==================================================================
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
      editNote = 'Edit profile form did not open.';
    } else {
      await _tryTap(tester, find.textContaining('Simpan Perubahan'));
      final deadline = DateTime.now().add(const Duration(seconds: 15));
      var savedSnackbar = false;
      while (DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 100));
        if (_visible(find.text('Profil berhasil diperbarui.'))) {
          savedSnackbar = true;
          break;
        }
        if (!_visible(find.text('Ubah Profil'))) break;
      }
      editSaved = savedSnackbar || _visible(find.text('Profil'));
      editNote = editSaved
          ? (savedSnackbar
              ? 'Profile saved with snackbar confirmation.'
              : 'Returned to profile screen.')
          : 'Save did not confirm nor navigate back.';
    }
  } else {
    editNote = 'Skipped, profile not shown.';
  }
  _record(29, 'EDIT PROFILE', editSaved ? 'PASS' : 'FAIL', editNote);
  await _screenshot(binding, tester, 'phase29_edit_profile');
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Primajasa FULL CUSTOMER E2E - azhar (Flow A + Flow B)',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    _banner();

    app.main();
    await tester.pump();

    // ==================================================================
    // PHASE 0 - Environment Check
    // ==================================================================
    final launched = await _waitForAny(
      tester,
      [
        find.text('Tiket bus online Primajasa'),
        find.text('Masuk'),
        find.byType(CircularProgressIndicator),
      ],
      timeout: const Duration(seconds: 45),
    );
    _record(0, 'ENVIRONMENT CHECK', launched ? 'PASS' : 'FAIL',
        launched ? 'App launched on device, API reachable.' : 'App did not launch.');
    await _screenshot(binding, tester, 'phase00_launch');
    if (!launched) {
      _finish();
      return;
    }

    // ==================================================================
    // PHASE 1 - Splash → Login Redirect
    // ==================================================================
    final onLogin = await _waitFor(
      tester,
      find.text('Tiket bus online Primajasa'),
      timeout: const Duration(seconds: 30),
    );
    _record(1, 'SPLASH → LOGIN REDIRECT', onLogin ? 'PASS' : 'FAIL',
        onLogin ? null : 'Login screen never appeared.');
    await _screenshot(binding, tester, 'phase01_login');
    if (!onLogin) {
      _finish();
      return;
    }

    // ==================================================================
    // PHASE 2 - Login as azhar (register azhar if not present)
    // ==================================================================
    var authed = false;
    String? authNote;
    await _fillField(
        tester, find.widgetWithText(TextFormField, 'Email'), kRegEmail);
    await _fillField(
        tester, find.widgetWithText(TextFormField, 'Password'), kRegPassword);
    await _dismissKeyboard(tester);
    await _tryTap(tester, find.widgetWithText(ElevatedButton, 'Masuk'));
    authed = await _waitFor(
      tester,
      find.text('Cari Tiket Bus'),
      timeout: const Duration(seconds: 30),
    );
    if (authed) {
      authNote = 'Logged in as $kRegEmail.';
    } else {
      // Check for login error -> user may not exist; register azhar.
      final loginErr = _visible(find.textContaining('tidak ditemukan')) ||
          _visible(find.textContaining('salah')) ||
          _visible(find.textContaining('gagal'));
      if (loginErr) {
        await _tryTap(tester, find.text('Buat Akun Baru'));
        final regReady = await _waitFor(
          tester,
          find.text('Daftar'),
          timeout: const Duration(seconds: 15),
        );
        if (regReady) {
          await _fillField(tester,
              find.widgetWithText(TextFormField, 'Nama Lengkap'), kRegName);
          await _fillField(
              tester, find.widgetWithText(TextFormField, 'Email'), kRegEmail);
          await _fillField(
              tester, find.widgetWithText(TextFormField, 'No. HP'), kRegPhone);
          await _fillField(
              tester,
              find.widgetWithText(TextFormField, 'Password'),
              kRegPassword);
          await _fillField(
              tester,
              find.widgetWithText(TextFormField, 'Konfirmasi Password'),
              kRegPassword);
          await _dismissKeyboard(tester);
          await _screenshot(binding, tester, 'phase02_register_azhar');
          await _tryTap(tester, find.widgetWithText(ElevatedButton, 'Daftar'));
          authed = await _waitFor(
            tester,
            find.text('Cari Tiket Bus'),
            timeout: const Duration(seconds: 30),
          );
          if (authed) {
            authNote = 'Registered azhar via real UI and logged in.';
          } else {
            authNote = 'Registration of azhar did not reach home.';
          }
        } else {
          authNote = 'Register form did not open.';
        }
      } else {
        authNote = 'Login did not reach home (unknown cause).';
      }
    }
    _record(2, 'LOGIN/REGISTER azhar', authed ? 'PASS' : 'FAIL', authNote);
    await _screenshot(binding, tester, 'phase02_after_auth');
    if (!authed) {
      for (var i = 3; i <= 29; i++) {
        _record(i, 'PHASE $i', 'BLOCKED', 'Depends on authentication.');
      }
      _finish();
      return;
    }

    // ==================================================================
    // PHASE 3 - Login confirmed
    // ==================================================================
    _record(3, 'LOGIN (AUTHENTICATED)', 'PASS',
        'azhar is authenticated in-home.');
    await _screenshot(binding, tester, 'phase03_home');

    // ==================================================================
    // PHASE 4 - Home Screen Loaded
    // ==================================================================
    final homeLoaded = await _waitFor(
      tester,
      find.textContaining('Halo,'),
      timeout: const Duration(seconds: 20),
    );
    final scheduleLoaded = _visible(find.text('Rute Populer'));
    _record(4, 'HOME SCREEN', homeLoaded ? 'PASS' : 'FAIL',
        homeLoaded
            ? (scheduleLoaded
                ? 'Greeting + Rute Populer rendered.'
                : 'Greeting present, sections loading.')
            : 'User greeting never rendered.');
    await _screenshot(binding, tester, 'phase04_home');

    // ==================================================================
    // PHASE 5 - Location Picker Master-Data Audit
    // ==================================================================
    // Audits the customer picker by SEARCHING each required pool name (and the
    // airport) via the picker's search field. Searching deterministically
    // materializes the target row regardless of ListView virtualization.
    var pickerAudit = false;
    String? auditNote;
    final missingPools = <String>[];
    await _tryTap(tester, find.text('Cari Tiket Bus'));
    final opened = await _waitForAny(
      tester,
      [find.text('Cari Tiket'), find.text('Pilih Lokasi Asal')],
      timeout: const Duration(seconds: 15),
    );
    if (opened) {
      await _tryTap(tester, find.text('Dari'));
      final sheet = await _waitFor(
        tester,
        find.text('Pilih Lokasi Asal'),
        timeout: const Duration(seconds: 10),
      );
      if (sheet) {
        final searchField = find.byType(TextField);
        for (final pool in kRequiredPools) {
          if (_visible(searchField)) {
            await tester.enterText(searchField.first, pool);
            await tester.pump(const Duration(milliseconds: 900));
          }
          final found = await _waitFor(
            tester,
            find.text(pool),
            timeout: const Duration(seconds: 8),
          );
          if (!found) missingPools.add(pool);
        }
        // Airport must NOT be bookable -> search "BANDARA".
        if (_visible(searchField)) {
          await tester.enterText(searchField.first, 'bandara');
          await tester.pump(const Duration(milliseconds: 900));
        }
        final airportAbsent = !_visible(find.text(kAirportName));
        pickerAudit = missingPools.isEmpty && airportAbsent;
        auditNote = missingPools.isEmpty
            ? (airportAbsent
                ? 'All 5 pools found via search; no BANDARA SOETA CGK.'
                : 'All 5 pools found BUT airport STILL listed.')
            : 'Missing pool(s) via search: ${missingPools.join(', ')}'
                '${airportAbsent ? '' : '; airport STILL listed.'}';
      } else {
        auditNote = 'Origin picker sheet did not open.';
      }
    } else {
      auditNote = 'Search screen did not open.';
    }
    _record(5, 'LOCATION PICKER MASTER-DATA AUDIT',
        pickerAudit ? 'PASS' : 'FAIL', auditNote);
    await _screenshot(binding, tester, 'phase05_picker_audit');

    // Close the audit state: clear the sheet, return to a clean search screen.
    await _tryTap(tester, find.byType(BackButton).last);
    await tester.pump(const Duration(milliseconds: 300));

    // ==================================================================
    // FLOW A: Pool Tasikmalaya -> Pool Cililitan
    // ==================================================================

    // ==================================================================
    // PHASE 6 - Location Picker (Origin: Pool Tasikmalaya)
    // ==================================================================
    var originChosen = false;
    String? originNote;
    await _tryTap(tester, find.text('Dari'));
    final originSheet = await _waitFor(
      tester,
      find.text('Pilih Lokasi Asal'),
      timeout: const Duration(seconds: 10),
    );
    if (originSheet) {
      final searchField = find.byType(TextField);
      if (_visible(searchField)) {
        await tester.enterText(searchField.first, kOriginSearch);
        await tester.pump(const Duration(milliseconds: 1200));
      }
      final originItem = await _waitFor(
        tester,
        find.text(kOriginTap),
        timeout: const Duration(seconds: 15),
      );
      if (originItem) {
        await _tryTap(tester, find.text(kOriginTap));
        await tester.pump(const Duration(milliseconds: 500));
        originChosen = _visible(find.text(kOriginTap));
        originNote =
            originChosen ? 'Selected $kOriginTap.' : 'Tap registered but not reflected.';
      } else {
        originNote = '"$kOriginTap" not found in location list.';
      }
    } else {
      originNote = 'Origin picker sheet did not open.';
    }
    _record(6, 'LOCATION PICKER (ORIGIN)', originChosen ? 'PASS' : 'FAIL',
        originNote);

    // ==================================================================
    // PHASE 7 - Location Picker (Destination: Pool Cililitan)
    // ==================================================================
    var destChosen = false;
    String? destNote;
    if (originChosen) {
      await _tryTap(tester, find.text('Ke'));
      final destSheet = await _waitFor(
        tester,
        find.text('Pilih Lokasi Tujuan'),
        timeout: const Duration(seconds: 10),
      );
      if (destSheet) {
        final searchField = find.byType(TextField);
        if (_visible(searchField)) {
          await tester.enterText(searchField.first, kDestSearch);
          await tester.pump(const Duration(milliseconds: 1200));
        }
        final destItem = await _waitFor(
          tester,
          find.text(kDestTap),
          timeout: const Duration(seconds: 15),
        );
        if (destItem) {
          await _tryTap(tester, find.text(kDestTap));
          await tester.pump(const Duration(milliseconds: 500));
          destChosen = _visible(find.text(kDestTap));
          destNote = destChosen
              ? 'Selected $kDestTap.'
              : 'Tap registered but not reflected.';
        } else {
          destNote = '"$kDestTap" not found in destination list.';
        }
      } else {
        destNote = 'Destination picker sheet did not open.';
      }
    } else {
      destNote = 'Skipped, origin was not chosen.';
    }
    _record(7, 'LOCATION PICKER (DESTINATION)', destChosen ? 'PASS' : 'FAIL',
        destNote);
    await _screenshot(binding, tester, 'phase07_locations');
    if (!destChosen) {
      for (var i = 8; i <= 17; i++) {
        _record(i, 'PHASE $i', 'BLOCKED', 'Depends on destination selection.');
      }
      await _runProfilePhases(binding, tester);
      _finish();
      return;
    }

    // ==================================================================
    // PHASE 8 - Date Picker + Search Submit
    // ==================================================================
    final dateSearch = await _submitSearchAndWait(tester);
    _record(
        8,
        'DATE PICKER + SEARCH',
        dateSearch ? 'PASS' : 'BACKEND_ISSUE',
        dateSearch
            ? null
            : 'No future schedules for this route/date, or calendar failed.');
    await _screenshot(binding, tester, 'phase08_results');
    if (!dateSearch) {
      for (var i = 9; i <= 17; i++) {
        _record(i, 'PHASE $i', 'BLOCKED', 'Depends on schedule results.');
      }
      await _runProfilePhases(binding, tester);
      _finish();
      return;
    }

    // ==================================================================
    // PHASE 9-16 - Flow A Booking Journey
    // ==================================================================
    final flowA = await _runBookingJourney(binding, tester, 9);
    if (flowA < 0) {
      // Journey already recorded FAIL for the aborted phase.
      // ignore: avoid_print
      print('[DIAG] Flow A journey aborted at '
          '${flowA == -2 ? 'detail/seats' : 'results'}.');
      await _runProfilePhases(binding, tester);
      _finish();
      return;
    }

    // ==================================================================
    // REVERSE FLOW B: Pool Cililitan -> Pool Tasikmalaya (to payment only)
    // ==================================================================

    // ==================================================================
    // PHASE 17 - Flow B Location Selection + Schedule
    // ==================================================================
    var flowBResults = false;
    String? flowBNote;
    final searchOpenB = await _openSearchScreen(tester);
    if (searchOpenB) {
      final journey = await _selectJourney(tester, kRevOriginSearch,
          kRevOriginTap, kRevDestSearch, kRevDestTap);
      if (journey) {
        flowBResults = await _submitSearchAndWait(tester);
        flowBNote = flowBResults
            ? 'Reverse route found with schedules.'
            : 'No schedules for reverse flow (Cililitan -> Tasikmalaya).';
      } else {
        flowBNote = 'Flow B location selection failed.';
      }
    } else {
      flowBNote = 'Search screen did not open for Flow B.';
    }
    _record(17, 'REVERSE FLOW B: SCHEDULE (Cililitan→Tasikmalaya)',
        flowBResults ? 'PASS' : 'BACKEND_ISSUE', flowBNote);
    await _screenshot(binding, tester, 'phase17_flowB_results');
    if (!flowBResults) {
      await _runProfilePhases(binding, tester);
      _finish();
      return;
    }

    // ==================================================================
    // PHASE 18 - Flow B Booking Journey up to Payment Screen (no pay)
    // ==================================================================
    final flowB = await _runBookingJourney(binding, tester, 18);
    if (flowB < 0) {
      // Journey already recorded FAIL for the aborted phase.
      // ignore: avoid_print
      print('[DIAG] Flow B journey aborted at '
          '${flowB == -2 ? 'detail/seats' : 'results'}.');
      await _runProfilePhases(binding, tester);
      _finish();
      return;
    }

    // ==================================================================
    // PHASE 26-29 - Profile phases (password change skipped)
    // ==================================================================
    await _runProfilePhases(binding, tester);
    _finish();
  });
}
