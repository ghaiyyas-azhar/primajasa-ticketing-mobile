import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:primajasa_app/app.dart';
import 'package:primajasa_app/core/api_client.dart';
import 'package:primajasa_app/data/repositories/booking_repository.dart';
import 'package:primajasa_app/data/repositories/home_repository.dart';
import 'package:primajasa_app/data/repositories/loyalty_repository.dart';
import 'package:primajasa_app/data/repositories/payment_repository.dart';
import 'package:primajasa_app/data/repositories/profile_repository.dart';
import 'package:primajasa_app/data/repositories/schedule_repository.dart';
import 'package:primajasa_app/data/repositories/seat_repository.dart';
import 'package:primajasa_app/data/repositories/ticket_repository.dart';
import 'package:primajasa_app/data/repositories/voucher_repository.dart';
import 'package:primajasa_app/presentation/screens/loyalty/loyalty_screen.dart';
import 'package:provider/provider.dart';

import 'helpers/mock_api_client.dart';

AppRepositories _repos(ApiClient client) => AppRepositories(
      home: HomeRepository(client),
      schedules: ScheduleRepository(client),
      seats: SeatRepository(client),
      vouchers: VoucherRepository(client),
      bookings: BookingRepository(client),
      payments: PaymentRepository(client),
      tickets: TicketRepository(client),
      profile: ProfileRepository(client),
      loyalty: LoyaltyRepository(client),
    );

Future<void> _pumpLoyalty(
  WidgetTester tester,
  Map<String, dynamic> data,
) async {
  final mock = MockApiClient(responses: {
    'GET /customer/loyalty': {
      'success': true,
      'message': 'Success.',
      'data': data,
    },
  });
  await tester.pumpWidget(
    Provider<AppRepositories>.value(
      value: _repos(mock.client),
      child: const MaterialApp(home: LoyaltyScreen()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('renders integer loyalty payload', (tester) async {
    await _pumpLoyalty(tester, {
      'loyalty_points': 125,
      'total_paid': 500000,
      'bookings_count': 3,
    });

    expect(find.text('125'), findsOneWidget);
    expect(find.text('Rp 500000'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('renders string-numeric loyalty payload without crashing',
      (tester) async {
    await _pumpLoyalty(tester, {
      'loyalty_points': '125',
      'total_paid': '250000.00',
      'bookings_count': '2',
    });

    expect(find.text('125'), findsOneWidget);
    expect(find.text('Rp 250000'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('renders zero for null loyalty values', (tester) async {
    await _pumpLoyalty(tester, {
      'loyalty_points': null,
      'total_paid': null,
      'bookings_count': null,
    });

    expect(find.text('0'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('malformed loyalty value falls back without crashing',
      (tester) async {
    await _pumpLoyalty(tester, {
      'loyalty_points': 'not-a-number',
      'total_paid': 'also-bad',
      'bookings_count': true,
    });

    expect(find.text('0'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
