/// Voucher (table `vouchers`, primary key `voucher_id`).
class Voucher {
  const Voucher({
    required this.voucherId,
    required this.code,
    required this.discountType,
    required this.discountValue,
    required this.minPurchase,
    required this.maxDiscount,
    required this.quota,
    required this.usedCount,
    required this.perUserLimit,
    this.expiredAt,
    this.status,
  });

  final int voucherId;

  final String code;

  /// `percentage` | `nominal`
  final String discountType;

  final double discountValue;

  final double minPurchase;

  final double maxDiscount;

  final int quota;

  final int usedCount;

  final int perUserLimit;

  final DateTime? expiredAt;

  final String? status;

  bool get isPercentage => discountType == 'percentage';

  String get discountLabel => isPercentage
      ? '${_trim(discountValue)}%'
      : 'Diskon ${_currency(discountValue)}';

  static String _trim(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';

  static String _currency(double value) => 'Rp${value.round()}';

  factory Voucher.fromJson(Map<String, dynamic> json) {
    final expired = json['expired_at'];
    return Voucher(
      voucherId: json['voucher_id'] as int? ?? 0,
      code: json['code'] as String? ?? '',
      discountType: json['discount_type'] as String? ?? 'nominal',
      discountValue: _asDouble(json['discount_value']),
      minPurchase: _asDouble(json['min_purchase']),
      maxDiscount: _asDouble(json['max_discount']),
      quota: json['quota'] as int? ?? 0,
      usedCount: json['used_count'] as int? ?? 0,
      perUserLimit: json['per_user_limit'] as int? ?? 0,
      expiredAt: expired == null
          ? null
          : DateTime.tryParse('$expired')?.toLocal(),
      status: json['status'] as String?,
    );
  }

  static double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value') ?? 0;
  }
}
