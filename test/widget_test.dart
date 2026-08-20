import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:primajasa_app/core/formatters.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('Fmt', () {
    test('money parses decimal strings', () {
      expect(Fmt.money('120000.00'), 120000.0);
      expect(Fmt.money('120000'), 120000.0);
      expect(Fmt.money(50000), 50000.0);
      expect(Fmt.money(null), 0.0);
      expect(Fmt.money('abc'), 0.0);
    });

    test('idr formats money', () {
      expect(Fmt.idr(120000), contains('Rp'));
      expect(Fmt.idr(0), contains('0'));
    });

    test('date and time format ISO strings', () {
      final iso = '2026-08-14 07:00:00';
      expect(Fmt.date(iso), contains('2026'));
      expect(Fmt.time(iso), '07:00');
    });

    test('malformed dates fall back to placeholder', () {
      expect(Fmt.date(null), '-');
      expect(Fmt.time('not-a-date'), '-');
    });
  });
}
