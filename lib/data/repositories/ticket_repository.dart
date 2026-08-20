import '../../core/api_client.dart';
import '../models/booking.dart';
import '../models/paginated.dart';

/// QR payload of `GET /api/customer/tickets/{booking}/qr`.
class TicketQr {
  const TicketQr({
    required this.bookingId,
    required this.bookingCode,
    required this.qrCode,
  });

  final int bookingId;

  final String bookingCode;

  /// The string encoded into the ticket QR (equals `booking_code`). The QR
  /// image itself is rendered client-side from this value.
  final String qrCode;

  factory TicketQr.fromJson(Map<String, dynamic> json) => TicketQr(
        bookingId: json['booking_id'] as int? ?? 0,
        bookingCode: json['booking_code'] as String? ?? '',
        qrCode: json['qr_code'] as String? ?? '',
      );
}

/// `GET /api/customer/tickets/*`.
class TicketRepository {
  TicketRepository(this._client);

  final ApiClient _client;

  /// Paid bookings (the "My Tickets" list).
  Future<Paginated<Booking>> myTickets({int perPage = 10}) async {
    final data = await _client.get('/customer/tickets', query: {
      'per_page': perPage,
    });
    return Paginated.fromJson(
      data as Map<String, dynamic>,
      Booking.fromJson,
    );
  }

  Future<Booking> detail(int bookingId) async {
    final data = await _client.get('/customer/tickets/$bookingId');
    return Booking.fromJson(data as Map<String, dynamic>);
  }

  Future<TicketQr> qr(int bookingId) async {
    final data = await _client.get('/customer/tickets/$bookingId/qr');
    return TicketQr.fromJson(data as Map<String, dynamic>);
  }
}
