import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:primajasa_app/app.dart';
import 'package:primajasa_app/core/api_client.dart';
import 'package:primajasa_app/core/formatters.dart';
import 'package:primajasa_app/data/models/schedule.dart';
import 'package:primajasa_app/data/repositories/booking_repository.dart';
import 'package:primajasa_app/data/repositories/home_repository.dart';
import 'package:primajasa_app/data/repositories/loyalty_repository.dart';
import 'package:primajasa_app/data/repositories/payment_repository.dart';
import 'package:primajasa_app/data/repositories/profile_repository.dart';
import 'package:primajasa_app/data/repositories/schedule_repository.dart';
import 'package:primajasa_app/data/repositories/seat_repository.dart';
import 'package:primajasa_app/data/repositories/ticket_repository.dart';
import 'package:primajasa_app/data/repositories/voucher_repository.dart';
import 'package:primajasa_app/presentation/screens/schedule/seat_map_screen.dart';
import 'package:provider/provider.dart';

import 'helpers/mock_api_client.dart';

const _scheduleId = 961;

Schedule _schedule() => Schedule.fromJson({
      'schedule_id': _scheduleId,
      'route_id': 1,
      'armada_id': 5,
      'departure_time': '2026-12-20T08:00:00',
      'arrival_time': '2026-12-20T16:00:00',
      'ticket_price': 150000,
      'total_seats': 40,
      'available_seats': 40,
      'status': 'active',
    });

Map<String, dynamic> _seat({
  required int id,
  required String number,
  String status = 'available',
  bool heldByMe = false,
  String? holdExpiresAt,
}) =>
    {
      'seat_id': id,
      'schedule_id': _scheduleId,
      'seat_number': number,
      'seat_status': status,
      'hold_expires_at': holdExpiresAt,
      'held_by': heldByMe ? 7 : (status == 'held' ? 8 : null),
      'is_held_by_me': heldByMe,
    };

List<Map<String, dynamic>> _gridSeats() => [
      for (var row = 1; row <= 3; row++)
        for (final col in ['A', 'B', 'C'])
          _seat(id: row * 10 + col.codeUnitAt(0) - 65, number: '$row$col'),
    ];

Map<String, dynamic> _seatMapEnvelope(List<Map<String, dynamic>> seats) => {
      'success': true,
      'message': 'Success.',
      'data': seats,
      'hold_duration_minutes': 15,
    };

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

Future<void> _pumpSeatMap(
  WidgetTester tester, {
  required Map<String, dynamic> responses,
  Schedule? schedule,
}) async {
  final mock = MockApiClient(responses: responses);
  await tester.pumpWidget(
    Provider<AppRepositories>.value(
      value: _repos(mock.client),
      child: MaterialApp(
        home: SeatMapScreen(scheduleId: _scheduleId, schedule: schedule),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('grid renders real-shaped seat map JSON', (tester) async {
    await _pumpSeatMap(
      tester,
      responses: {
        'GET /customer/schedules/$_scheduleId/seat-map':
            _seatMapEnvelope(_gridSeats()),
      },
    );

    expect(find.text('Supir'), findsOneWidget);
    expect(find.text('A'), findsWidgets);
    expect(find.text('B'), findsWidgets);
    expect(find.text('C'), findsWidgets);

    expect(find.textContaining('Data kursi belum tersedia'), findsNothing);
    expect(find.text('Kursi tidak tersedia.'), findsNothing);

    // Bottom bar reflects the initial zero selection.
    expect(find.text('Belum ada kursi dipilih'), findsOneWidget);
    expect(find.text('Rp0'), findsOneWidget);
  });

  testWidgets('empty seat map shows honest empty message', (tester) async {
    await _pumpSeatMap(
      tester,
      responses: {
        'GET /customer/schedules/$_scheduleId/seat-map': _seatMapEnvelope([]),
      },
    );

    expect(find.textContaining('Data kursi belum tersedia di server.'),
        findsOneWidget);
    expect(find.textContaining('Hubungi admin'), findsOneWidget);
  });

  testWidgets('seat map API error surfaces backend message with retry',
      (tester) async {
    await _pumpSeatMap(
      tester,
      responses: {
        'GET /customer/schedules/$_scheduleId/seat-map': const MockHttp(
          422,
          {
            'success': false,
            'message': 'Validation failed.',
            'errors': {
              'schedule_id': ['Jadwal sudah berangkat.']
            },
          },
        ),
      },
    );

    expect(find.text('Jadwal sudah berangkat.'), findsOneWidget);
    expect(find.text('Validation failed.'), findsNothing);
    expect(find.text('Coba Lagi'), findsOneWidget);
    expect(find.text('Lanjutkan'), findsNothing);
  });

  testWidgets('missing schedule extra still renders grid and Rp0 price',
      (tester) async {
    await _pumpSeatMap(
      tester,
      schedule: null,
      responses: {
        'GET /customer/schedules/$_scheduleId/seat-map':
            _seatMapEnvelope(_gridSeats()),
      },
    );

    expect(find.text('Supir'), findsOneWidget);
    expect(find.text('Rp0'), findsOneWidget);
    expect(find.text('Belum ada kursi dipilih'), findsOneWidget);
  });

  testWidgets('selecting a seat propagates ticket price from schedule extra',
      (tester) async {
    await _pumpSeatMap(
      tester,
      schedule: _schedule(),
      responses: {
        'GET /customer/schedules/$_scheduleId/seat-map':
            _seatMapEnvelope(_gridSeats()),
      },
    );

    await tester.tap(find.text('A').first);
    await tester.pump();

    expect(find.text('1 kursi dipilih'), findsOneWidget);
    expect(find.text(Fmt.idr(150000)), findsOneWidget);

    final continueButton =
        tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Lanjutkan'));
    expect(continueButton.onPressed, isNotNull);
  });

  testWidgets('booked and foreign-held seats are not selectable',
      (tester) async {
    await _pumpSeatMap(
      tester,
      schedule: _schedule(),
      responses: {
        'GET /customer/schedules/$_scheduleId/seat-map': _seatMapEnvelope([
          _seat(id: 11, number: '1A', status: 'booked'),
          _seat(
            id: 12,
            number: '1B',
            status: 'held',
            holdExpiresAt: DateTime.now().add(const Duration(minutes: 10))
                .toIso8601String(),
          ),
          _seat(id: 13, number: '1C'),
        ]),
      },
    );

    await tester.tap(find.text('A').first);
    await tester.pump();
    expect(find.text('Belum ada kursi dipilih'), findsOneWidget);

    await tester.tap(find.text('B').first);
    await tester.pump();
    expect(find.text('Belum ada kursi dipilih'), findsOneWidget);

    await tester.tap(find.text('C').first);
    await tester.pump();
    expect(find.text('1 kursi dipilih'), findsOneWidget);
  });

  testWidgets("own hold shows countdown banner and stays selectable",
      (tester) async {
    await _pumpSeatMap(
      tester,
      schedule: _schedule(),
      responses: {
        'GET /customer/schedules/$_scheduleId/seat-map': _seatMapEnvelope([
          _seat(
            id: 21,
            number: '2A',
            status: 'held',
            heldByMe: true,
            holdExpiresAt: DateTime.now().add(const Duration(minutes: 9))
                .toIso8601String(),
          ),
          _seat(id: 22, number: '2B'),
        ]),
      },
    );

    expect(find.textContaining('kursi Anda di-hold'), findsOneWidget);
    expect(find.textContaining('untuk 15 menit'), findsOneWidget);
    expect(find.text('Supir'), findsOneWidget);
  });
}
