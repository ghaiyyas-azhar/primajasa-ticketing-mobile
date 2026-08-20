import '../../core/api_client.dart';
import '../models/booking.dart';
import '../models/paginated.dart';

/// Passenger draft submitted when creating a booking.
class PassengerDraft {
  const PassengerDraft({
    required this.seatId,
    required this.fullName,
    required this.email,
    required this.phone,
  });

  final int seatId;

  final String fullName;

  final String email;

  final String phone;

  Map<String, dynamic> toJson() => {
        'seat_id': seatId,
        'full_name': fullName,
        'email': email,
        'phone': phone,
      };
}

/// `GET/POST /api/customer/bookings`.
class BookingRepository {
  BookingRepository(this._client);

  final ApiClient _client;

  /// `GET /bookings?status&per_page`.
  Future<Paginated<Booking>> list({String? status, int perPage = 10}) async {
    final data = await _client.get('/customer/bookings', query: {
      'per_page': perPage,
      if (status != null && status.isNotEmpty) 'status': status,
    });
    return Paginated.fromJson(
      data as Map<String, dynamic>,
      Booking.fromJson,
    );
  }

  /// `GET /bookings/history` — backend forces per_page to 20.
  Future<Paginated<Booking>> history() async {
    final data = await _client.get('/customer/bookings/history');
    return Paginated.fromJson(
      data as Map<String, dynamic>,
      Booking.fromJson,
    );
  }

  /// `GET /bookings/{booking}` — full detail.
  Future<Booking> detail(int bookingId) async {
    final data = await _client.get('/customer/bookings/$bookingId');
    return Booking.fromJson(data as Map<String, dynamic>);
  }

  /// `POST /bookings` — creates the booking (and its payment record).
  Future<Booking> create({
    required int scheduleId,
    int? voucherId,
    required List<PassengerDraft> passengers,
  }) async {
    final data = await _client.post('/customer/bookings', data: {
      'schedule_id': scheduleId,
      'voucher_id': ?voucherId,
      'passengers': passengers.map((p) => p.toJson()).toList(),
    });
    return Booking.fromJson(data as Map<String, dynamic>);
  }

  /// `POST /bookings/{booking}/cancel`.
  Future<Booking> cancel(int bookingId) async {
    final data = await _client.post('/customer/bookings/$bookingId/cancel');
    return Booking.fromJson(data as Map<String, dynamic>);
  }
}
