import '../../core/api_client.dart';
import '../models/payment.dart';

/// `POST /api/customer/payments/{booking}`,
/// `GET /payments/{payment}`,
/// `POST /payments/{payment}/retry`,
/// `GET /payments/{payment}/status`.
class PaymentRepository {
  PaymentRepository(this._client);

  final ApiClient _client;

  /// Idempotent — returns the booking's latest payment or creates one.
  Future<Payment> createForBooking(int bookingId) async {
    final data = await _client.post('/customer/payments/$bookingId');
    return Payment.fromJson(data as Map<String, dynamic>);
  }

  Future<Payment> detail(int paymentId) async {
    final data = await _client.get('/customer/payments/$paymentId');
    return Payment.fromJson(data as Map<String, dynamic>);
  }

  /// Re-issue a snap token for a pending/failed payment. Returns the NEW
  /// payment row (with a fresh `midtrans_order_id` and `snap_token`).
  Future<Payment> retry(int paymentId) async {
    final data = await _client.post('/customer/payments/$paymentId/retry');
    return Payment.fromJson(data as Map<String, dynamic>);
  }

  /// Query Midtrans and reconcile the payment, returning the fresh state.
  Future<Payment> status(int paymentId) async {
    final data = await _client.get('/customer/payments/$paymentId/status');
    return Payment.fromJson(data as Map<String, dynamic>);
  }
}
