library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:primajasa_app/main.dart' as app;
import 'package:primajasa_app/presentation/widgets/schedule_card.dart';

const String kLoginEmail = 'e2e.flutter@primajasa.test';
const String kLoginPassword = 'E2ePass#123';

const String kOriginSearch = 'Leuwi Panjang';
const String kOriginTap = 'TERM LEUWI PANJANG';
const String kDestSearch = 'Cililitan';
const String kDestTap = 'POOL CILILITAN';

const String kTargetDate = '2026-09-09';
const int kTargetDay = 9;

const Duration _defaultTimeout = Duration(seconds: 20);

class _StepResult {
  _StepResult(this.name, this.status, [this.note]);
  final String name;
  final String status;
  final String? note;

  @override
  String toString() =>
      '[$name]: $status${note == null ? '' : ' - $note'}';
}

final List<_StepResult> _results = <_StepResult>[];

void _record(String name, String status, [String? note]) {
  final r = _StepResult(name, status, note);
  _results.add(r);
  // ignore: avoid_print
  print('  [PHASE 7][$name] '
      '[${DateTime.now().toIso8601String().substring(11, 23)}]');
  // ignore: avoid_print
  print('       ${status == 'PASS' ? '✓' : '✗'} $status'
      '${note == null ? '' : ' - $note'}');
}

void _finish() {
  // ignore: avoid_print
  print('\n=========================================');
  final passes = _results.where((r) => r.status == 'PASS').length;
  final fails = _results.where((r) => r.status == 'FAIL').length;
  final blocked = _results.where((r) => r.status == 'BLOCKED').length;
  // ignore: avoid_print
  print('PHASE 7 TOTAL: ${_results.length} | PASS: $passes | FAIL: $fails '
      '| BLOCKED: $blocked');
  // ignore: avoid_print
  print('=========================================');
  for (final r in _results) {
    // ignore: avoid_print
    print('  $r');
  }
  // ignore: avoid_print
  print('=========================================\n');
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('PHASE 7 - Future schedule customer flow (Sep 9, 2026)',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // ignore: avoid_print
    print('\n========================================================');
    // ignore: avoid_print
    print('  PHASE 7 - FUTURE SCHEDULE CUSTOMER FLOW');
    // ignore: avoid_print
    print('  Target date: $kTargetDate | Route: $kOriginTap -> $kDestTap');
    // ignore: avoid_print
    print('========================================================\n');

    app.main();
    await tester.pump();

    // LOGIN
    final onLogin = await _waitFor(
      tester,
      find.text('Tiket bus online Primajasa'),
      timeout: const Duration(seconds: 45),
    );
    _record('LOGIN SCREEN', onLogin ? 'PASS' : 'FAIL',
        onLogin ? null : 'Login screen did not appear.');
    if (!onLogin) {
      _finish();
      return;
    }

    await _fillField(tester, find.widgetWithText(TextFormField, 'Email'),
        kLoginEmail);
    await _fillField(tester,
        find.widgetWithText(TextFormField, 'Password'), kLoginPassword);
    await _dismissKeyboard(tester);
    await _tryTap(tester, find.widgetWithText(ElevatedButton, 'Masuk'));
    final homeLoaded = await _waitFor(
      tester,
      find.text('Cari Tiket Bus'),
      timeout: const Duration(seconds: 30),
    );
    _record('LOGIN', homeLoaded ? 'PASS' : 'FAIL',
        homeLoaded ? 'Logged in, home reached.' : 'Login did not reach home.');
    if (!homeLoaded) {
      _finish();
      return;
    }

    // SEARCH
    await _tryTap(tester, find.text('Cari Tiket Bus'));
    final searchOpen = await _waitForAny(
      tester,
      [find.text('Cari Tiket'), find.text('Pilih Lokasi Asal')],
      timeout: const Duration(seconds: 15),
    );
    _record('SEARCH SCREEN', searchOpen ? 'PASS' : 'FAIL', null);
    if (!searchOpen) {
      _finish();
      return;
    }

    // ORIGIN
    await _tryTap(tester, find.text('Dari'));
    final originSheet =
        await _waitFor(tester, find.text('Pilih Lokasi Asal'),
            timeout: const Duration(seconds: 10));
    var originChosen = false;
    if (originSheet) {
      final searchField = find.byType(TextField);
      if (_visible(searchField)) {
        await tester.enterText(searchField.first, kOriginSearch);
        await tester.pump(const Duration(milliseconds: 1200));
      }
      final originItem = await _waitFor(
          tester, find.text(kOriginTap), timeout: const Duration(seconds: 15));
      if (originItem) {
        await _tryTap(tester, find.text(kOriginTap));
        await tester.pump(const Duration(milliseconds: 500));
        originChosen = _visible(find.text(kOriginTap));
      }
    }
    _record('ORIGIN SELECT', originChosen ? 'PASS' : 'FAIL',
        originChosen ? kOriginTap : null);

    // DESTINATION
    var destChosen = false;
    if (originChosen) {
      await _tryTap(tester, find.text('Ke'));
      final destSheet =
          await _waitFor(tester, find.text('Pilih Lokasi Tujuan'),
              timeout: const Duration(seconds: 10));
      if (destSheet) {
        final searchField = find.byType(TextField);
        if (_visible(searchField)) {
          await tester.enterText(searchField.first, kDestSearch);
          await tester.pump(const Duration(milliseconds: 1200));
        }
        final destItem = await _waitFor(
            tester, find.text(kDestTap), timeout: const Duration(seconds: 15));
        if (destItem) {
          await _tryTap(tester, find.text(kDestTap));
          await tester.pump(const Duration(milliseconds: 500));
          destChosen = _visible(find.text(kDestTap));
        }
      }
    }
    _record('DESTINATION SELECT', destChosen ? 'PASS' : 'FAIL',
        destChosen ? kDestTap : null);

    // DATE PICKER -> Sep 9, 2026
    var dateChosen = false;
    String? dateNote;
    if (destChosen) {
      await _tryTap(tester, find.text('Tanggal Berangkat'));
      final pickerOpened = await _waitFor(
          tester, find.byType(CalendarDatePicker),
          timeout: const Duration(seconds: 10));
      if (pickerOpened) {
        // Today is 2026-09-04; picker opens on the current (Sep 2026) month.
        // Target day 9 is in the same month => tap directly.
        final dayFinder = find.descendant(
          of: find.byType(CalendarDatePicker),
          matching: find.text('$kTargetDay'),
        );
        if (_visible(dayFinder)) {
          await tester.tap(dayFinder.first);
          await tester.pump(const Duration(milliseconds: 300));
          await _tryTap(tester, find.text('OK'));
          await tester.pump(const Duration(milliseconds: 400));
          dateChosen = !_visible(find.text('Pilih tanggal'));
          dateNote = dateChosen
              ? 'Selected $kTargetDay (Sep 2026).'
              : 'Date field still shows placeholder.';
        } else {
          dateNote = 'Day $kTargetDay not found in Sep 2026 calendar.';
        }
      } else {
        dateNote = 'CalendarDatePicker never appeared.';
      }
    } else {
      dateNote = 'Skipped, destination not chosen.';
    }
    _record('DATE PICKER (Sep 9)', dateChosen ? 'PASS' : 'FAIL', dateNote);

    // SEARCH SUBMIT -> RESULT LIST
    var resultShown = false;
    String? resultNote;
    if (dateChosen) {
      await _tryTap(tester, find.text('Cari Jadwal'));
      resultShown = await _waitFor(
          tester, find.byType(ScheduleCard),
          timeout: const Duration(seconds: 25));
      if (resultShown) {
        resultNote = 'Schedule cards rendered for $kTargetDate.';
      } else if (_visible(find.text('Jadwal tidak ditemukan'))) {
        resultNote = 'Empty state for Sep 9, 2026.';
      } else {
        resultNote = 'Neither cards nor empty state appeared.';
      }
      resultShown = _visible(find.byType(ScheduleCard));
    } else {
      resultNote = 'Skipped, date not chosen.';
    }
    _record('SCHEDULE RESULTS (Sep 9)', resultShown ? 'PASS' : 'FAIL',
        resultNote);
    if (!resultShown) {
      _finish();
      return;
    }

    // SCHEDULE DETAIL
    await _tryTap(tester, find.byType(ScheduleCard).first);
    final detailShown = await _waitFor(tester, find.text('Detail Jadwal'),
        timeout: const Duration(seconds: 15));
    _record('SCHEDULE DETAIL', detailShown ? 'PASS' : 'FAIL', null);

    // SEAT MAP
    var seatMapOpen = false;
    if (detailShown) {
      final cta = find.textContaining('Pilih Kursi');
      final ctaReady = await _waitForAny(tester, [cta, find.text('Kursi Penuh')],
          timeout: const Duration(seconds: 15));
      if (ctaReady) {
        await _tryTap(tester, cta);
        seatMapOpen = await _waitForAny(
            tester, [find.text('Terisi'), find.text('Kursi tidak tersedia.')],
            timeout: const Duration(seconds: 20));
      }
    }
    _record('SEAT MAP', seatMapOpen ? 'PASS' : 'FAIL',
        seatMapOpen ? null : 'Seat map did not load.');

    // SEAT SELECTION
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
      seatNote = seatSelected ? null : 'No available seat found.';
    } else if (emptyGrid) {
      seatNote = 'Seat grid empty though schedule has seats.';
    } else {
      seatNote = 'No seat cells rendered.';
    }
    _record('SEAT SELECTION', seatSelected ? 'PASS' : 'FAIL', seatNote);

    // HOLD SEAT -> BOOKING FORM
    var bookingFormOpen = false;
    String? holdNote;
    if (seatSelected) {
      var tapped = await _tryTap(tester, find.text('Lanjutkan'));
      if (!tapped) {
        await tester.pump(const Duration(milliseconds: 600));
        tapped = await _tryTap(tester, find.text('Lanjutkan'));
      }
      if (tapped) {
        bookingFormOpen = await _waitFor(tester, find.text('Data Penumpang'),
            timeout: const Duration(seconds: 20));
        holdNote =
            bookingFormOpen ? null : 'Passenger form never opened.';
      } else {
        holdNote = '"Lanjutkan" button not tappable.';
      }
    }
    _record('HOLD SEAT -> BOOKING', bookingFormOpen ? 'PASS' : 'FAIL',
        holdNote);

    _finish();
  });
}
