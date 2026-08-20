import 'passenger.dart';
import 'payment.dart';
import 'schedule.dart';
import 'user.dart';
import 'voucher.dart';

/// Booking (table `bookings`, primary key `booking_id`).
///
/// `booking_status`: `waiting_payment` | `paid` | `confirmed` | `cancelled`
/// | `expired` | `refunded`.
class Booking {
  const Booking({
    required this.bookingId,
    required this.userId,
    required this.scheduleId,
    required this.bookingCode,
    required this.totalPrice,
    required this.discountAmount,
    required this.bookingStatus,
    this.voucherId,
    this.bookingDatetime,
    this.paymentDeadline,
    this.qrToken,
    this.user,
    this.schedule,
    this.voucher,
    this.passengers,
    this.payment,
  });

  final int bookingId;

  final int userId;

  final int scheduleId;

  final String bookingCode;

  final double totalPrice;

  final double discountAmount;

  final String bookingStatus;

  final int? voucherId;

  final DateTime? bookingDatetime;

  final DateTime? paymentDeadline;

  final String? qrToken;

  final User? user;

  final Schedule? schedule;

  final Voucher? voucher;

  final List<Passenger>? passengers;

  final Payment? payment;

  double get subtotal => totalPrice + discountAmount;

  bool get isWaitingPayment => bookingStatus == 'waiting_payment';

  bool get isPaid => bookingStatus == 'paid';

  bool get isConfirmed => bookingStatus == 'confirmed';

  bool get isCancelled => bookingStatus == 'cancelled';

  bool get isExpired => bookingStatus == 'expired';

  /// The paid/confirmed booking statuses that produce a ticket.
  bool get hasTicket => isPaid || isConfirmed;

  factory Booking.fromJson(Map<String, dynamic> json) {
    final schedule = json['schedule'];
    final payment = json['payment'];
    final voucher = json['voucher'];
    final user = json['user'];
    final rawPassengers = json['passengers'];

    return Booking(
      bookingId: json['booking_id'] as int? ?? 0,
      userId: json['user_id'] as int? ?? 0,
      scheduleId: json['schedule_id'] as int? ?? 0,
      bookingCode: json['booking_code'] as String? ?? '',
      totalPrice: _asDouble(json['total_price']),
      discountAmount: _asDouble(json['discount_amount']),
      bookingStatus: json['booking_status'] as String? ?? '',
      voucherId: json['voucher_id'] as int?,
      bookingDatetime: _date(json['booking_datetime']),
      paymentDeadline: _date(json['payment_deadline']),
      qrToken: json['qr_token'] as String?,
      user: user is Map<String, dynamic> ? User.fromJson(user) : null,
      schedule: schedule is Map<String, dynamic>
          ? Schedule.fromJson(schedule)
          : null,
      voucher: voucher is Map<String, dynamic>
          ? Voucher.fromJson(voucher)
          : null,
      payment: payment is Map<String, dynamic>
          ? Payment.fromJson(payment)
          : null,
      passengers: rawPassengers is List
          ? rawPassengers
              .whereType<Map<String, dynamic>>()
              .map(Passenger.fromJson)
              .toList()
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
