import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../data/models/payment.dart';
import '../data/repositories/payment_repository.dart';

/// Payment orchestration: opens Midtrans Snap in the app's webview and
/// polls `GET /payments/{payment}/status` until a terminal status is reached.
///
/// Terminal statuses: `success` | `expired` | `failed` | `cancelled` |
/// `refunded`. `success` triggers ticket creation (booking -> paid).
class PaymentService extends ChangeNotifier {
  PaymentService(this._repository);

  final PaymentRepository _repository;

  bool _polling = false;

  Payment? _lastPayment;

  String? _error;

  bool get isPolling => _polling;

  Payment? get lastPayment => _lastPayment;

  String? get error => _error;

  /// Poll payment [paymentId] until terminal. Returns the final payment.
  /// Throws [ApiException] if polling times out.
  Future<Payment> waitForTerminal(
    int paymentId, {
    Duration interval = const Duration(seconds: 4),
    int maxAttempts = 45,
    void Function(Payment payment)? onUpdate,
  }) async {
    _polling = true;
    _error = null;
    notifyListeners();

    try {
      for (var attempt = 0; attempt < maxAttempts; attempt++) {
        await Future<void>.delayed(interval);
        final payment = await _repository.status(paymentId);
        _lastPayment = payment;
        onUpdate?.call(payment);
        notifyListeners();
        if (payment.isTerminal) {
          return payment;
        }
      }
      throw const ApiException(
        message: 'Waktu tunggu pembayaran habis. Periksa status pembayaran '
            'Anda lalu coba lagi.',
      );
    } finally {
      _polling = false;
      notifyListeners();
    }
  }

  void setError(String message) {
    _error = message;
    notifyListeners();
  }

  void clear() {
    _error = null;
    _lastPayment = null;
    notifyListeners();
  }
}
