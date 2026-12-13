import '../../core/api_client.dart';
import '../models/faq.dart';

class FaqRepository {
  FaqRepository(this._client);

  final ApiClient _client;

  Future<List<Faq>> getAllActive() async {
    final data = await _client.get('/customer/faqs');
    if (data is List && data.isNotEmpty) {
      return data.map((e) => Faq.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }
}
