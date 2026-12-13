import '../../core/api_client.dart';

/// `GET /api/customer/loyalty` + `POST /api/customer/bookings/{code}/rate`.
class LoyaltyRepository {
  LoyaltyRepository(this._client);

  final ApiClient _client;

  Future<Map<String, dynamic>> fetch() async {
    final data = await _client.get('/customer/loyalty');
    if (data is Map<String, dynamic>) return data;
    return <String, dynamic>{};
  }

  Future<void> rate({
    required String bookingCode,
    required int rating,
    String? comment,
  }) async {
    await _client.post('/customer/bookings/$bookingCode/rate', data: {
      'rating': rating,
      if (comment != null && comment.isNotEmpty) 'comment': comment,
    });
  }
}
