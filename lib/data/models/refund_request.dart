import 'booking.dart';

/// Refund request (table `refund_requests`, primary key `refund_id`).
///
/// `status`: `pending` | `approved` | `rejected` | `cancelled`.
class RefundRequest {
  const RefundRequest({
    required this.refundId,
    required this.bookingId,
    required this.reason,
    required this.refundAmount,
    required this.status,
    this.rejectionNote,
    this.processedAt,
    this.booking,
  });

  final int refundId;

  final int bookingId;

  final String reason;

  final double refundAmount;

  final String status;

  final String? rejectionNote;

  final DateTime? processedAt;

  final Booking? booking;

  bool get isPending => status == 'pending';

  factory RefundRequest.fromJson(Map<String, dynamic> json) {
    final booking = json['booking'];
    return RefundRequest(
      refundId: json['refund_id'] as int? ?? 0,
      bookingId: json['booking_id'] as int? ?? 0,
      reason: json['reason'] as String? ?? '',
      refundAmount: _asDouble(json['refund_amount']),
      status: json['status'] as String? ?? '',
      rejectionNote: json['rejection_note'] as String?,
      processedAt: _date(json['processed_at']),
      booking: booking is Map<String, dynamic>
          ? Booking.fromJson(booking)
          : null,
    );
  }

  static DateTime? _date(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse('$value')?.toLocal();
  }

  static double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value') ?? 0;
  }
}
