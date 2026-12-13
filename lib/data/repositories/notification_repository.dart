import '../../core/api_client.dart';
import '../models/notification.dart';
import '../models/paginated.dart';

class NotificationRepository {
  NotificationRepository(this._client);

  final ApiClient _client;

  Future<Paginated<Notification>> _fetchPage({
    int page = 1,
    int perPage = 20,
  }) async {
    final data = await _client.get(
      '/customer/notifications',
      query: {'page': page, 'per_page': perPage},
    );
    if (data is Map<String, dynamic>) {
      return Paginated.fromJson(data, Notification.fromJson);
    }
    return Paginated<Notification>(
      items: [],
      currentPage: page,
      lastPage: page,
      perPage: perPage,
      total: 0,
    );
  }

  Future<List<Notification>> getAll() async {
    final page = await _fetchPage(page: 1);
    return page.items;
  }

  Future<Paginated<Notification>> getPage({
    int page = 1,
    int perPage = 20,
  }) async {
    return _fetchPage(page: page, perPage: perPage);
  }

  Future<Notification?> get(int id) async {
    final data = await _client.get('/customer/notifications/$id');
    if (data is Map<String, dynamic>) {
      return Notification.fromJson(data);
    }
    return null;
  }

  Future<void> markAsRead(int id) async {
    await _client.put('/customer/notifications/$id/read');
  }

  Future<void> markAllAsRead() async {
    await _client.put('/customer/notifications/read-all');
  }

  Future<Map<String, dynamic>> getPreferences() async {
    final data = await _client.get('/customer/notification-preferences');
    if (data is Map<String, dynamic>) {
      return data;
    }
    return {};
  }

  Future<void> updatePreferences(Map<String, dynamic> preferences) async {
    await _client.put('/customer/notification-preferences', data: preferences);
  }

  Future<void> registerDeviceToken({
    required String token,
    required String platform,
  }) async {
    await _client.post(
      '/customer/device-token',
      data: {'token': token, 'platform': platform},
    );
  }

  Future<void> unregisterDeviceToken(String token) async {
    await _client.delete('/customer/device-token', data: {'token': token});
  }
}
