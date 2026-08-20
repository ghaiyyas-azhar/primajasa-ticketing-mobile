/// Seat (table `seats`, primary key `seat_id`).
///
/// `seat_status`: `available` | `held` | `booked`.
class Seat {
  const Seat({
    required this.seatId,
    required this.scheduleId,
    required this.seatNumber,
    required this.seatStatus,
    this.holdExpiresAt,
  });

  final int seatId;

  final int scheduleId;

  final String seatNumber;

  final String seatStatus;

  final DateTime? holdExpiresAt;

  bool get isAvailable => seatStatus == 'available';

  bool get isHeld => seatStatus == 'held';

  bool get isBooked => seatStatus == 'booked';

  factory Seat.fromJson(Map<String, dynamic> json) {
    final hold = json['hold_expires_at'];
    return Seat(
      seatId: json['seat_id'] as int? ?? 0,
      scheduleId: json['schedule_id'] as int? ?? 0,
      seatNumber: json['seat_number'] as String? ?? '',
      seatStatus: json['seat_status'] as String? ?? 'available',
      holdExpiresAt: hold == null
          ? null
          : DateTime.tryParse('$hold')?.toLocal(),
    );
  }
}
