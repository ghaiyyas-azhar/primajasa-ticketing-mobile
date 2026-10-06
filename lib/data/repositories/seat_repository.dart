import '../../core/api_client.dart';
import '../models/seat.dart';

/// `POST /api/customer/seats/{seat}/hold` and
/// `POST /api/customer/seats/{seat}/release`.
///
/// The hold duration is server-authoritative: this client never sends a
/// `minutes` value, and [ScheduleRepository.seatMap] publishes the backend
/// duration as `holdDurationMinutes` for the countdown.
class SeatRepository {
  SeatRepository(this._client);

  final ApiClient _client;

  /// Hold [seatId] for [scheduleId].
  ///
  /// [scheduleId] is required because the backend requires it: it is what
  /// proves the seat belongs to the schedule being booked. Omitting it would
  /// be a 422, and it would also defeat the schedule-ownership check.
  ///
  /// Throws [ApiException] with status 409 when another customer holds the
  /// seat, 422 when it is booked or the schedule does not match, and 429 when
  /// rate limited.
  Future<Seat> hold(int seatId, {required int scheduleId}) async {
    final data = await _client.post(
      '/customer/seats/$seatId/hold',
      data: {'schedule_id': scheduleId},
    );
    return Seat.fromJson(data as Map<String, dynamic>);
  }

  /// Release this customer's own hold on [seatId].
  ///
  /// Throws [ApiException] with status 409 when the hold belongs to somebody
  /// else and 422 when there is no hold to release (including a booked seat).
  Future<Seat> release(int seatId, {required int scheduleId}) async {
    final data = await _client.post(
      '/customer/seats/$seatId/release',
      data: {'schedule_id': scheduleId},
    );
    return Seat.fromJson(data as Map<String, dynamic>);
  }
}
