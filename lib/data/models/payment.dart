import 'booking.dart';

/// Payment (table `payments`, primary key `payment_id`).
///
/// `payment_status`: `pending` | `paid` | `expired` | `failed` |
/// `cancelled` | `refunded`. The backend writes `paid` on a settled
/// transaction — there is no `success` status.
class Payment {
  const Payment({
    required this.paymentId,
    required this.bookingId,
    required this.midtransOrderId,
    required this.snapToken,
    required this.paymentStatus,
    required this.amount,
    this.transactionId,
    this.paymentMethod,
    this.paidAt,
    this.booking,
  });

  final int paymentId;

  final int bookingId;

  final String midtransOrderId;

  final String snapToken;

  final String paymentStatus;

  final double amount;

  final String? transactionId;

  final String? paymentMethod;

  final DateTime? paidAt;

  final Booking? booking;

  bool get isPending => paymentStatus == 'pending';

  bool get isSuccess => paymentStatus == 'paid';

  bool get isExpired => paymentStatus == 'expired';

  bool get isFailed => paymentStatus == 'failed';

  bool get isTerminal => isSuccess || isExpired || isFailed ||
      paymentStatus == 'cancelled' ||
      paymentStatus == 'refunded';

  /// Whether a retry is allowed by the backend
  /// (`POST /payments/{payment}/retry`).
  bool get isRetryable => isPending || isFailed;

  factory Payment.fromJson(Map<String, dynamic> json) {
    final booking = json['booking'];
    final paid = json['paid_at'];
    return Payment(
      paymentId: json['payment_id'] as int? ?? 0,
      bookingId: json['booking_id'] as int? ?? 0,
      midtransOrderId: json['midtrans_order_id'] as String? ?? '',
      snapToken: json['snap_token'] as String? ?? '',
      paymentStatus: json['payment_status'] as String? ?? 'pending',
      amount: _asDouble(json['amount']),
      transactionId: json['transaction_id'] as String?,
      paymentMethod: json['payment_method'] as String?,
      paidAt: paid == null
          ? null
          : DateTime.tryParse('$paid')?.toLocal(),
      booking: booking is Map<String, dynamic>
          ? Booking.fromJson(booking)
          : null,
    );
  }

  static double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value') ?? 0;
  }
}
