import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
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
import 'package:primajasa_app/presentation/screens/schedule/schedule_detail_screen.dart';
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

Future<void> _pumpDetail(
  WidgetTester tester,
  Map<String, dynamic> responses,
) async {
  final mock = MockApiClient(responses: responses);
  await tester.pumpWidget(
    Provider<AppRepositories>.value(
      value: _repos(mock.client),
      child: const MaterialApp(
        home: ScheduleDetailScreen(scheduleId: 1),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  testWidgets('past schedule surfaces backend Validation failed message',
      (tester) async {
    await _pumpDetail(tester, {
      'GET /customer/schedules/1': const MockHttp(
        422,
        {
          'success': false,
          'message': 'Validation failed.',
          'errors': {
            'schedule_id': ['Jadwal sudah berangkat.']
          },
        },
      ),
    });

    expect(find.text('Jadwal sudah berangkat.'), findsOneWidget);
    expect(find.text('Validation failed.'), findsNothing);
    expect(find.text('Coba Lagi'), findsOneWidget);
    expect(find.text('Detail Jadwal'), findsOneWidget);
  });

  testWidgets('not-found schedule shows friendly not-found message',
      (tester) async {
    await _pumpDetail(tester, {
      'GET /customer/schedules/1': const MockHttp(
        404,
        {'success': false, 'message': 'Endpoint not found.', 'errors': null},
      ),
    });

    expect(find.text('Data tidak ditemukan.'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
  });

  testWidgets('bookable schedule detail renders seat selection entry point',
      (tester) async {
    await _pumpDetail(tester, {
      'GET /customer/schedules/1': {
        'success': true,
        'message': 'Success.',
        'data': {
          'schedule_id': 1,
          'route_id': 1,
          'armada_id': 1,
          'departure_time': '2026-12-20T08:00:00',
          'arrival_time': '2026-12-20T11:00:00',
          'ticket_price': 120000,
          'total_seats': 40,
          'available_seats': 12,
          'status': 'active',
        },
      },
    });

    expect(find.text('Pilih Kursi (12 tersedia)'), findsOneWidget);
  });
}
