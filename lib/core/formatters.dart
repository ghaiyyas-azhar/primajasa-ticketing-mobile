import 'package:flutter/foundation.dart' show debugPrint;
import 'package:intl/intl.dart';

/// Formatting helpers for money, dates and times returned by the API.
///
/// The backend serializes money columns as decimal strings (`"120000.00"`)
/// and datetimes as ISO 8601 (UTC) strings.
class Fmt {
  Fmt._();

  static final NumberFormat _idr = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp',
    decimalDigits: 0,
  );

  /// `"120000.00"` (or `120000`) -> `120000.0`. Malformed input yields 0.
  static double money(Object? value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString().replaceAll(',', '.')) ?? 0;
  }

  static int count(Object? value, {int fallback = 0, String label = 'value'}) {
    if (value == null) return fallback;
    if (value is num) return value.toInt();
    final text = value.toString().trim();
    final parsed = int.tryParse(text) ?? double.tryParse(text)?.toInt();
    if (parsed != null) return parsed;
    debugPrint('Fmt.count: malformed $label=$value, using $fallback');
    return fallback;
  }

  static String idr(Object? value) => _idr.format(money(value));

  /// Parse ISO-8601 API value into a local [DateTime] (null-safe).
  static DateTime? parseDate(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value.toLocal();
    return DateTime.tryParse(value.toString())?.toLocal();
  }

  static String dateTime(Object? value) {
    final parsed = parseDate(value);
    if (parsed == null) return '-';
    return DateFormat('EEEE, d MMMM yyyy · HH:mm', 'id_ID').format(parsed);
  }

  static String date(Object? value) {
    final parsed = parseDate(value);
    if (parsed == null) return '-';
    return DateFormat('d MMMM yyyy', 'id_ID').format(parsed);
  }

  static String time(Object? value) {
    final parsed = parseDate(value);
    if (parsed == null) return '-';
    return DateFormat('HH:mm', 'id_ID').format(parsed);
  }

  /// Compact label for the schedule list, e.g. `07:00 – 10:30`.
  static String departureArrival(Object? departure, Object? arrival) {
    final dep = parseDate(departure);
    final arr = parseDate(arrival);
    if (dep == null) return '-';
    if (arr == null) return DateFormat('HH:mm', 'id_ID').format(dep);
    return '${DateFormat('HH:mm', 'id_ID').format(dep)} – '
        '${DateFormat('HH:mm', 'id_ID').format(arr)}';
  }
}
