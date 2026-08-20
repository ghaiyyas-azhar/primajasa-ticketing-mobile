import '../../core/api_client.dart';
import '../models/seat.dart';

/// `POST /api/customer/seats/{seat}/hold`.
///
/// Seat release is intentionally NOT implemented — the backend rejects every
/// release with 422 ("Release seat tidak didukung"). Holds are released
/// automatically by the system (expiry, cancellation, reschedule rollback).
class SeatRepository {
  SeatRepository(this._client);

  final ApiClient _client;

  /// Hold a seat for [minutes] (1–30, default 10). Returns the updated seat.
  Future<Seat> hold(int seatId, {int minutes = 10}) async {
    final data = await _client.post(
      '/customer/seats/$seatId/hold',
      data: {'minutes': minutes},
    );
    return Seat.fromJson(data as Map<String, dynamic>);
  }
}
