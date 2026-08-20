import 'seat.dart';

/// Passenger (table `passengers`, primary key `passenger_id`).
class Passenger {
  const Passenger({
    required this.passengerId,
    required this.bookingId,
    required this.fullName,
    required this.email,
    required this.phone,
    this.userId,
    this.seatId,
    this.seat,
  });

  final int passengerId;

  final int bookingId;

  final String fullName;

  final String email;

  final String phone;

  final int? userId;

  final int? seatId;

  final Seat? seat;

  String get seatLabel => seat?.seatNumber ?? '-';

  factory Passenger.fromJson(Map<String, dynamic> json) {
    final seat = json['seat'];
    return Passenger(
      passengerId: json['passenger_id'] as int? ?? 0,
      bookingId: json['booking_id'] as int? ?? 0,
      fullName: json['full_name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      userId: json['user_id'] as int?,
      seatId: json['seat_id'] as int?,
      seat: seat is Map<String, dynamic> ? Seat.fromJson(seat) : null,
    );
  }
}
