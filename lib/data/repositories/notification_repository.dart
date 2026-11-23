import '../../core/api_client.dart';
import '../models/notification.dart';

class NotificationRepository {
  NotificationRepository(this._client);

  final ApiClient _client;

  Future<List<Notification>> getAll() async {
    final data = await _client.get('/customer/notifications');
    if (data is List) {
      return data.map((e) => Notification.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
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
    await _client.post('/customer/device-token', data: {
      'token': token,
      'platform': platform,
    });
  }

  Future<void> unregisterDeviceToken(String token) async {
    await _client.delete('/customer/device-token', data: {'token': token});
  }
}
