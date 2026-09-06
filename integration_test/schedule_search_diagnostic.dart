// TARGETED DIAGNOSTIC: Tests the exact schedule search flow end-to-end.
// Phase 1: Direct HTTP to backend to confirm data exists.
// Phase 2: Flutter repository search to compare.
// Phase 3: UI automation to reproduce the user-visible bug.

library;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:primajasa_app/core/config.dart';
import 'package:primajasa_app/main.dart' as app;

const String kEmail = 'e2e.flutter@primajasa.test';
const String kPassword = 'E2ePass#123';
const Duration _timeout = Duration(seconds: 30);

void _log(String msg) {
  // ignore: avoid_print
  print('[DIAG] $msg');
}

Future<bool> _waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = _timeout,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 300));
    if (finder.evaluate().isNotEmpty) return true;
  }
  return finder.evaluate().isNotEmpty;
}

Future<bool> _tryTap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) return false;
  try {
    await tester.ensureVisible(finder.first);
    await tester.pump(const Duration(milliseconds: 150));
  } catch (_) {}
  await tester.tap(finder.first);
  await tester.pump();
  return true;
}

Future<void> _fillField(WidgetTester tester, Finder field, String value) async {
  await tester.enterText(field.first, value);
  await tester.pump();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Schedule search diagnostic', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    // =================================================================
    // PHASE 1: Direct HTTP to backend - confirm schedules exist
    // =================================================================
    _log('========================================');
    _log('PHASE 1: Direct HTTP backend verification');
    _log('========================================');

    final dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      headers: {'Accept': 'application/json'},
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
    ));

    // Step 1.1: Login via HTTP to get a valid token
    _log('--- Step 1.1: Login via HTTP ---');
    String? token;
    try {
      final loginResp = await dio.post('/auth/login', data: {
        'email': kEmail,
        'password': kPassword,
        'device_name': 'diagnostic',
      });
      _log('Login status: ${loginResp.statusCode}');
      _log('Login response keys: ${(loginResp.data as Map).keys.toList()}');
      final loginData = loginResp.data;
      if (loginData is Map && loginData['success'] == true) {
        final data = loginData['data'] as Map<String, dynamic>;
        token = data['token'] as String?;
        _log('Token received: ${token != null && token.isNotEmpty}');
      }
    } catch (e) {
      _log('Login FAILED: $e');
    }

    if (token == null || token.isEmpty) {
      _log('ABORT: Could not authenticate via HTTP');
      return;
    }

    dio.options.headers['Authorization'] = 'Bearer $token';

    // Step 1.2: Fetch locations to discover valid IDs
    _log('--- Step 1.2: Fetch locations ---');
    List<dynamic> allLocations = [];
    try {
      final locResp = await dio.get('/customer/locations', queryParameters: {
        'per_page': 100,
      });
      _log('Locations status: ${locResp.statusCode}');
      final locBody = locResp.data as Map<String, dynamic>;
      final locData = locBody['data'] as Map<String, dynamic>;
      final locItems = locData['data'] as List;
      allLocations = locItems;
      _log('Total locations: ${locItems.length}');
      // Print first 10 for discovery
      for (var i = 0; i < locItems.length.clamp(0, 10); i++) {
        final loc = locItems[i] as Map<String, dynamic>;
        _log('  Location ${loc['location_id']}: ${loc['location_name']} '
            '(${loc['location_type']}, ${loc['city']})');
      }
    } catch (e) {
      _log('Locations fetch FAILED: $e');
    }

    // Step 1.3: Fetch routes to find valid origin/destination pairs
    _log('--- Step 1.3: Fetch routes ---');
    List<dynamic> allRoutes = [];
    try {
      final routeResp = await dio.get('/customer/routes', queryParameters: {
        'per_page': 100,
      });
      _log('Routes status: ${routeResp.statusCode}');
      final routeBody = routeResp.data as Map<String, dynamic>;
      final routeData = routeBody['data'] as Map<String, dynamic>;
      final routeItems = routeData['data'] as List;
      allRoutes = routeItems;
      _log('Total routes: ${routeItems.length}');
      for (var i = 0; i < routeItems.length.clamp(0, 10); i++) {
        final route = routeItems[i] as Map<String, dynamic>;
        final originName =
            (route['origin'] as Map<String, dynamic>?)?['location_name'] ??
                '?';
        final destName =
            (route['destination'] as Map<String, dynamic>?)?['location_name'] ??
                '?';
        _log('  Route ${route['route_id']}: '
            '${route['origin_location_id']}($originName) -> '
            '${route['destination_location_id']}($destName) '
            '[${route['status']}]');
      }
    } catch (e) {
      _log('Routes fetch FAILED: $e');
    }

    // Step 1.4: Search schedules with TODAY's date using known routes
    _log('--- Step 1.4: Search schedules (direct HTTP) ---');
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final todayStr =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final tomorrowStr =
        '${tomorrow.year}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';
    _log('Today date: $todayStr');
    _log('Tomorrow date: $tomorrowStr');

    // Try routes with TODAY's date (where data exists)
    final results = <Map<String, dynamic>>[];
    for (var i = 0; i < allRoutes.length.clamp(0, 15); i++) {
      final route = allRoutes[i] as Map<String, dynamic>;
      final originId = route['origin_location_id'];
      final destId = route['destination_location_id'];
      if (originId == null || destId == null) continue;
      final originName =
          (route['origin'] as Map<String, dynamic>?)?['location_name'] ?? '?';
      final destName =
          (route['destination'] as Map<String, dynamic>?)?['location_name'] ??
              '?';
      final status = route['status'];

      _log('  Testing route ${route['route_id']}: '
          '$originName($originId) -> $destName($destId) [$status]');

      try {
        final schedResp = await dio.get('/customer/schedules', queryParameters: {
          'origin_location_id': originId,
          'destination_location_id': destId,
          'departure_date': todayStr,
          'per_page': 10,
        });
        final schedBody = schedResp.data as Map<String, dynamic>;
        final schedData = schedBody['data'] as Map<String, dynamic>;
        final schedItems = schedData['data'] as List;
        _log('    -> HTTP ${schedResp.statusCode}, items: ${schedItems.length}');
        if (schedItems.isNotEmpty) {
          results.add({
            'origin_id': originId,
            'origin_name': originName,
            'dest_id': destId,
            'dest_name': destName,
            'date': todayStr,
            'count': schedItems.length,
            'first_schedule': schedItems[0],
          });
          _log('    -> FOUND ${schedItems.length} schedules!');
        }
      } catch (e) {
        _log('    -> FAILED: $e');
      }
    }

    // Also try the known working combo: LEUWI PANJANG(25) -> CILILITAN(1)
    _log('--- Step 1.4b: Search LEUWI PANJANG(25) -> CILILITAN(1) ---');
    _log('  Today ($todayStr):');
    try {
      final resp = await dio.get('/customer/schedules', queryParameters: {
        'origin_location_id': 25,
        'destination_location_id': 1,
        'departure_date': todayStr,
        'per_page': 20,
      });
      final body = resp.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>;
      final items = data['data'] as List;
      _log('  -> HTTP ${resp.statusCode}, items: ${items.length}, '
          'total: ${data['total']}');
      for (final item in items) {
        final s = item as Map<String, dynamic>;
        _log('    Schedule #${s['schedule_id']}: '
            'dep=${s['departure_time']}, price=${s['ticket_price']}, '
            'seats=${s['available_seats']}, status=${s['status']}');
      }
    } catch (e) {
      _log('  -> FAILED: $e');
    }

    _log('  Tomorrow ($tomorrowStr):');
    try {
      final resp = await dio.get('/customer/schedules', queryParameters: {
        'origin_location_id': 25,
        'destination_location_id': 1,
        'departure_date': tomorrowStr,
        'per_page': 20,
      });
      final body = resp.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>;
      final items = data['data'] as List;
      _log('  -> HTTP ${resp.statusCode}, items: ${items.length}, '
          'total: ${data['total']}');
    } catch (e) {
      _log('  -> FAILED: $e');
    }

    // Also try the specific known combo: Pool Cililitan -> Pool Bandung
    _log('--- Step 1.4b: Search Pool Cililitan -> Pool Bandung ---');
    int? cililitanId;
    int? bandungId;
    for (final loc in allLocations) {
      final name = (loc as Map<String, dynamic>)['location_name'] as String? ?? '';
      final id = loc['location_id'];
      if (name.toUpperCase().contains('CILILITAN')) {
        cililitanId = id;
        _log('  Found Cililitan: id=$id, name=$name');
      }
      if (name.toUpperCase().contains('BANDUNG')) {
        bandungId = id;
        _log('  Found Bandung: id=$id, name=$name');
      }
    }

    if (cililitanId != null && bandungId != null) {
      _log('  Searching Cililitan($cililitanId) -> Bandung($bandungId) '
          'on $todayStr');
      try {
        final resp = await dio.get('/customer/schedules', queryParameters: {
          'origin_location_id': cililitanId,
          'destination_location_id': bandungId,
          'departure_date': todayStr,
          'per_page': 20,
        });
        final body = resp.data as Map<String, dynamic>;
        final data = body['data'] as Map<String, dynamic>;
        final items = data['data'] as List;
        _log('  -> HTTP ${resp.statusCode}, items: ${items.length}');
        _log('  -> total: ${data['total']}, last_page: ${data['last_page']}');
        for (final item in items) {
          final s = item as Map<String, dynamic>;
          _log('    Schedule #${s['schedule_id']}: '
              'route=${s['route_id']}, departure=${s['departure_time']}, '
              'price=${s['ticket_price']}, seats=${s['available_seats']}, '
              'status=${s['status']}');
        }
      } catch (e) {
        _log('  -> FAILED: $e');
      }
    } else {
      _log('  Could not find both Cililitan and Bandung');
      if (cililitanId == null) _log('  Cililitan NOT FOUND in locations');
      if (bandungId == null) _log('  Bandung NOT FOUND in locations');
    }

    // =================================================================
    // PHASE 2: Flutter app UI test
    // =================================================================
    _log('========================================');
    _log('PHASE 2: Flutter UI automation');
    _log('========================================');

    app.main();
    await tester.pump();

    // Wait for login screen
    final onLogin = await _waitFor(
      tester,
      find.text('Tiket bus online Primajasa'),
      timeout: const Duration(seconds: 30),
    );
    _log('Login screen visible: $onLogin');
    if (!onLogin) return;

    // Login
    await _fillField(tester, find.widgetWithText(TextFormField, 'Email'), kEmail);
    await _fillField(tester, find.widgetWithText(TextFormField, 'Password'), kPassword);
    await _tryTap(tester, find.widgetWithText(ElevatedButton, 'Masuk'));

    final onHome = await _waitFor(
      tester,
      find.text('Cari Tiket Bus'),
      timeout: const Duration(seconds: 30),
    );
    _log('Home screen visible: $onHome');
    if (!onHome) return;

    // Navigate to search
    await _tryTap(tester, find.text('Cari Tiket Bus'));
    final searchOpen = await _waitFor(tester, find.text('Cari Tiket'),
        timeout: const Duration(seconds: 15));
    _log('Search screen visible: $searchOpen');
    if (!searchOpen) return;

    // Pick origin - try to find TERM LEUWI PANJANG
    await _tryTap(tester, find.text('Dari'));
    // Wait for location sheet
    final sheetVisible = await _waitFor(
        tester, find.text('Pilih Lokasi Asal'),
        timeout: const Duration(seconds: 10));
    _log('Origin picker sheet visible: $sheetVisible');
    await tester.pump(const Duration(milliseconds: 500));

    // Search for LEUWI PANJANG in the location list
    // Must tap the search field first to focus it, then enter text
    final searchField = find.byType(TextField);
    if (searchField.evaluate().isNotEmpty) {
      _log('Search field found in picker, focusing and typing LEUWI...');
      await tester.tap(searchField.first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(searchField.first, 'LEUWI');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle(const Duration(seconds: 3));
    }

    // Find a ListTile containing LEUWI (or tap first available)
    final allTiles = find.byType(ListTile);
    final tileCount = allTiles.evaluate().length;
    _log('Location tiles after search: $tileCount');

    // Log visible location texts
    final originTexts = find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    _log('Visible texts after origin search: ${originTexts.take(20).join(" | ")}');

    // Try to find tile with LEUWI
    Finder? targetOriginTile;
    for (var i = 0; i < tileCount; i++) {
      final tile = allTiles.at(i);
      final tileWidget = tile.evaluate().first.widget;
      if (tileWidget is ListTile) {
        final title = tileWidget.title;
        final subtitle = tileWidget.subtitle;
        final titleText = title is Text ? (title.data ?? '') : '';
        final subText = subtitle is Text ? (subtitle.data ?? '') : '';
        _log('  Tile $i: title="$titleText" sub="$subText"');
        if (titleText.toUpperCase().contains('LEUWI')) {
          targetOriginTile = tile;
          _log('  -> Found LEUWI tile!');
        }
      }
    }

    if (targetOriginTile != null) {
      await tester.tap(targetOriginTile);
      await tester.pump(const Duration(milliseconds: 500));
    } else if (allTiles.evaluate().isNotEmpty) {
      _log('LEUWI tile not found, tapping first available tile');
      await tester.tap(allTiles.first);
      await tester.pump(const Duration(milliseconds: 500));
    }

    // Pick destination - try to find POOL CILILITAN
    await _tryTap(tester, find.text('Ke'));
    final destSheet = await _waitFor(
        tester, find.text('Pilih Lokasi Tujuan'),
        timeout: const Duration(seconds: 10));
    _log('Destination picker sheet visible: $destSheet');
    await tester.pump(const Duration(milliseconds: 500));

    // Search for CILILITAN - tap field first to focus
    final destSearchField = find.byType(TextField);
    if (destSearchField.evaluate().isNotEmpty) {
      _log('Search field found in dest picker, focusing and typing CILILITAN...');
      await tester.tap(destSearchField.first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(destSearchField.first, 'CILILITAN');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle(const Duration(seconds: 3));
    }

    final destTiles = find.byType(ListTile);
    final destTileCount = destTiles.evaluate().length;
    _log('Dest location tiles after search: $destTileCount');

    // Find tile with CILILITAN in the title
    Finder? targetDestTile;
    for (var i = 0; i < destTileCount; i++) {
      final tile = destTiles.at(i);
      final tileWidget = tile.evaluate().first.widget;
      if (tileWidget is ListTile) {
        final title = tileWidget.title;
        final titleText = title is Text ? (title.data ?? '') : '';
        _log('  Dest tile $i: title="$titleText"');
        if (titleText.toUpperCase().contains('CILILITAN')) {
          targetDestTile = tile;
          _log('  -> Found CILILITAN tile!');
          break; // Take first match (POOL CILILITAN, id=1)
        }
      }
    }

    if (targetDestTile != null) {
      await tester.tap(targetDestTile);
      await tester.pump(const Duration(milliseconds: 500));
    } else if (destTiles.evaluate().isNotEmpty) {
      _log('CILILITAN tile not found, tapping first available');
      await tester.tap(destTiles.first);
      await tester.pump(const Duration(milliseconds: 500));
    }

    // Pick date (TODAY - not tomorrow!)
    await _tryTap(tester, find.text('Tanggal Berangkat'));
    final pickerOpen = await _waitFor(
        tester, find.byType(CalendarDatePicker),
        timeout: const Duration(seconds: 10));
    _log('Date picker visible: $pickerOpen');
    if (pickerOpen) {
      // Pick today's date (where schedules exist)
      final dayFinder = find.descendant(
        of: find.byType(CalendarDatePicker),
        matching: find.text('${today.day}'),
      );
      _log('Today ${today.day} found in picker: ${dayFinder.evaluate().isNotEmpty}');
      if (dayFinder.evaluate().isNotEmpty) {
        await tester.tap(dayFinder.first);
        await tester.pump(const Duration(milliseconds: 300));
        await _tryTap(tester, find.text('OK'));
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    // Log the current state before searching
    final textsBeforeSearch = find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    _log('Texts before search: ${textsBeforeSearch.take(20).join(" | ")}');

    // Tap search
    await _tryTap(tester, find.text('Cari Jadwal'));
    _log('Search button tapped');

    // Wait for result - check what appears
    await tester.pump(const Duration(seconds: 3));

    final resultTexts = find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    _log('Result texts: ${resultTexts.take(25).join(" | ")}');

    // Check for empty state or results
    final hasEmptyState =
        resultTexts.any((t) => t.contains('Jadwal tidak ditemukan'));
    final hasCards = find.byType(Text).evaluate().any((e) =>
        ((e.widget as Text).data ?? '').contains('jadwal'));
    _log('Empty state visible: $hasEmptyState');
    _log('Schedule related text found: $hasCards');

    // Wait more and recheck
    await tester.pump(const Duration(seconds: 5));
    final finalTexts = find
        .byType(Text)
        .evaluate()
        .map((e) => (e.widget as Text).data ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    _log('Final texts: ${finalTexts.take(30).join(" | ")}');

    final finalEmptyState =
        finalTexts.any((t) => t.contains('Jadwal tidak ditemukan'));
    final finalError =
        finalTexts.any((t) => t.contains('Gagal'));
    _log('Final empty state: $finalEmptyState');
    _log('Final error: $finalError');
    _log('========================================');
    _log('DIAGNOSTIC COMPLETE');
    _log('========================================');
  });
}
