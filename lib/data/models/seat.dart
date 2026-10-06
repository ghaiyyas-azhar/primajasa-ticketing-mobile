/// Seat (table `seats`, primary key `seat_id`).
///
/// `seat_status`: `available` | `held` | `booked`.
///
/// [heldByMe] mirrors the backend's `is_held_by_me`, which the seat map
/// computes server-side. The UI never derives ownership locally.
class Seat {
  const Seat({
    required this.seatId,
    required this.scheduleId,
    required this.seatNumber,
    required this.seatStatus,
    this.holdExpiresAt,
    this.heldByMe = false,
  });

  final int seatId;

  final int scheduleId;

  final String seatNumber;

  final String seatStatus;

  final DateTime? holdExpiresAt;

  /// Whether this hold belongs to the authenticated customer.
  final bool heldByMe;

  bool get isAvailable => seatStatus == 'available';

  bool get isHeld => seatStatus == 'held';

  bool get isBooked => seatStatus == 'booked';

  /// Whether the hold has already lapsed, judged locally for countdown
  /// display only. Availability itself always comes from the backend.
  bool get isHoldLapsed {
    final expiry = holdExpiresAt;
    return isHeld && expiry != null && !expiry.isAfter(DateTime.now());
  }

  /// Whether the hold is still active and owned by this customer.
  bool get isMyActiveHold => heldByMe && isHeld && !isHoldLapsed;

  /// Seconds left on this customer's hold.
  ///
  /// Null when the seat is not this customer's hold. Zero when the hold has
  /// lapsed, so the caller can tell "expired, refetch" apart from "not mine".
  int? get holdSecondsLeft {
    final expiry = holdExpiresAt;
    if (!heldByMe || !isHeld || expiry == null) return null;
    final seconds = expiry.difference(DateTime.now()).inSeconds;
    return seconds > 0 ? seconds : 0;
  }

  factory Seat.fromJson(Map<String, dynamic> json) {
    final hold = json['hold_expires_at'];
    return Seat(
      seatId: json['seat_id'] as int? ?? 0,
      scheduleId: json['schedule_id'] as int? ?? 0,
      seatNumber: json['seat_number'] as String? ?? '',
      seatStatus: json['seat_status'] as String? ?? 'available',
      heldByMe: json['is_held_by_me'] as bool? ?? false,
      holdExpiresAt: hold == null
          ? null
          : DateTime.tryParse('$hold')?.toLocal(),
    );
  }
}
