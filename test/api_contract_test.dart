import 'package:flutter_test/flutter_test.dart';
import 'package:primajasa_app/data/models/notification.dart';
import 'package:primajasa_app/data/models/user.dart';
import 'package:primajasa_app/core/formatters.dart';
import 'package:primajasa_app/data/repositories/loyalty_repository.dart';
import 'package:primajasa_app/data/repositories/notification_repository.dart';

import 'helpers/mock_api_client.dart';

void main() {
  test('parses loyalty response envelope', () async {
    final mock = MockApiClient(
      responses: {
        'GET /customer/loyalty': {
          'success': true,
          'message': 'Success.',
          'data': {
            'loyalty_points': 125,
            'total_paid': '250000.00',
            'bookings_count': 2,
          },
        },
      },
    );

    final data = await LoyaltyRepository(mock.apiClient).fetch();

    expect(data['loyalty_points'], 125);
    expect(data['total_paid'], '250000.00');
    expect(data['bookings_count'], 2);
  });

  test('parses loyalty numeric variants without runtime cast errors', () {
    expect(Fmt.count(125, label: 'test'), 125);
    expect(Fmt.count(125.9, label: 'test'), 125);
    expect(Fmt.count('125', label: 'test'), 125);
    expect(Fmt.count(null, label: 'test'), 0);
    expect(Fmt.count('not-a-number', label: 'test'), 0);

    final user = User.fromJson({
      'user_id': 1,
      'name': 'Test',
      'email': 'test@example.com',
      'phone': '0800',
      'loyalty_points': '125',
    });
    expect(user.loyaltyPoints, 125);
  });

  test('parses notification pagination metadata and pages', () async {
    final mock = MockApiClient(
      responses: {
        'GET /customer/notifications?page=1&per_page=20': {
          'success': true,
          'data': {
            'current_page': 1,
            'last_page': 2,
            'per_page': 20,
            'total': 2,
            'data': [
              {
                'notification_id': 1,
                'type': 'booking',
                'title': 'One',
                'message': 'First',
                'is_read': false,
                'created_at': '2026-01-01T00:00:00Z',
              },
            ],
          },
        },
        'GET /customer/notifications?page=2&per_page=20': {
          'success': true,
          'data': {
            'current_page': 2,
            'last_page': 2,
            'per_page': 20,
            'total': 2,
            'data': [
              {
                'notification_id': 2,
                'type': 'payment',
                'title': 'Two',
                'message': 'Second',
                'is_read': true,
                'created_at': '2026-01-02T00:00:00Z',
              },
            ],
          },
        },
      },
    );
    final repository = NotificationRepository(mock.apiClient);

    final first = await repository.getPage();
    final second = await repository.getPage(page: 2);

    expect(first.items.single, isA<Notification>());
    expect(first.currentPage, 1);
    expect(first.lastPage, 2);
    expect(first.perPage, 20);
    expect(first.total, 2);
    expect(first.hasMore, isTrue);
    expect(second.items.single.notificationId, 2);
    expect(second.hasMore, isFalse);
  });
}
