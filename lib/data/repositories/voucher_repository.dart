import '../../core/api_client.dart';
import '../models/paginated.dart';
import '../models/voucher.dart';

/// Result of `POST /api/customer/vouchers/validate`.
class VoucherValidation {
  const VoucherValidation({
    required this.voucher,
    required this.discount,
  });

  final Voucher voucher;

  final double discount;
}

/// `GET /api/customer/vouchers` + `POST /api/customer/vouchers/validate`.
///
/// The `GET /vouchers/{id}` show route is not used by the app — its route
/// binding is ambiguous on the backend (`show(string $code)` vs model-bound
/// `{voucher}`). Voucher lookup always goes through `validate`.
class VoucherRepository {
  VoucherRepository(this._client);

  final ApiClient _client;

  Future<Paginated<Voucher>> active({int perPage = 10}) async {
    final data = await _client.get('/customer/vouchers', query: {
      'per_page': perPage,
    });
    return Paginated.fromJson(
      data as Map<String, dynamic>,
      Voucher.fromJson,
    );
  }

  /// Validate a voucher code against a booking subtotal.
  /// Throws [ApiException] (422) when invalid / below minimum purchase.
  Future<VoucherValidation> validate(String code, double subtotal) async {
    final data = await _client.post('/customer/vouchers/validate', data: {
      'code': code,
      'subtotal': subtotal.toStringAsFixed(2),
    });
    final map = data as Map<String, dynamic>;
    return VoucherValidation(
      voucher: Voucher.fromJson(map['voucher'] as Map<String, dynamic>),
      discount: _asDouble(map['discount']),
    );
  }

  static double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value') ?? 0;
  }
}
