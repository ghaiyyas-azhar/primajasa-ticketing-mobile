import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:primajasa_app/app.dart';
import 'package:primajasa_app/core/api_client.dart';
import 'package:primajasa_app/data/models/booking.dart';
import 'package:primajasa_app/data/models/payment.dart';
import 'package:primajasa_app/data/repositories/booking_repository.dart';
import 'package:primajasa_app/data/repositories/home_repository.dart';
import 'package:primajasa_app/data/repositories/loyalty_repository.dart';
import 'package:primajasa_app/data/repositories/payment_repository.dart';
import 'package:primajasa_app/data/repositories/profile_repository.dart';
import 'package:primajasa_app/data/repositories/schedule_repository.dart';
import 'package:primajasa_app/data/repositories/seat_repository.dart';
import 'package:primajasa_app/data/repositories/ticket_repository.dart';
import 'package:primajasa_app/data/repositories/voucher_repository.dart';
import 'package:primajasa_app/presentation/screens/payment/payment_screen.dart';

const _deadlineWarning =
    'Batas waktu pembayaran booking ini sudah lewat. Silakan buat booking '
    'baru.';

class _FakeBookings extends BookingRepository {
  _FakeBookings(this.onDetail) : super(ApiClient());

  final Future<Booking> Function(int bookingId) onDetail;

  int calls = 0;

  @override
  Future<Booking> detail(int bookingId) {
    calls++;
    return onDetail(bookingId);
  }
}

class _FakePayments extends PaymentRepository {
  _FakePayments({required this.onCreate, required this.onRetry})
      : super(ApiClient());

  final Future<Payment> Function(int bookingId) onCreate;

  final Future<Payment> Function(int paymentId) onRetry;

  int createCalls = 0;

  int retryCalls = 0;

  @override
  Future<Payment> createForBooking(int bookingId) {
    createCalls++;
    return onCreate(bookingId);
  }

  @override
  Future<Payment> retry(int paymentId) {
    retryCalls++;
    return onRetry(paymentId);
  }
}

AppRepositories _repos({
  required BookingRepository bookings,
  required PaymentRepository payments,
}) {
  final client = ApiClient();
  return AppRepositories(
    home: HomeRepository(client),
    schedules: ScheduleRepository(client),
    seats: SeatRepository(client),
    vouchers: VoucherRepository(client),
    bookings: bookings,
    payments: payments,
    tickets: TicketRepository(client),
    profile: ProfileRepository(client),
    loyalty: LoyaltyRepository(client),
  );
}

Booking _booking({
  double total = 150000,
  String status = 'waiting_payment',
  DateTime? deadline,
}) {
  return Booking.fromJson({
    'booking_id': 7,
    'user_id': 1,
    'schedule_id': 10,
    'booking_code': 'PRM-0007',
    'total_price': total,
    'discount_amount': 0,
    'booking_status': status,
    'payment_deadline': deadline?.toIso8601String(),
  });
}

Payment _payment({
  String status = 'pending',
  String snapToken = 'snap-abc',
  double amount = 150000,
}) {
  return Payment.fromJson({
    'payment_id': 3,
    'booking_id': 7,
    'midtrans_order_id': 'midtrans-7-1',
    'snap_token': snapToken,
    'payment_status': status,
    'amount': amount,
  });
}

Future<void> _pumpHost(
  WidgetTester tester, {
  required AppRepositories repos,
  required Booking booking,
}) async {
  await tester.pumpWidget(
    Provider<AppRepositories>.value(
      value: repos,
      child: MaterialApp(
        home: PaymentScreen(bookingId: 7, booking: booking),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  group('PaymentScreen load', () {
    testWidgets(
        'always re-reads the booking from the server instead of trusting '
        'the copy handed over by the previous screen', (tester) async {
      final bookings = _FakeBookings((_) async => _booking(total: 150000));
      final payments = _FakePayments(
        onCreate: (_) async => _payment(),
        onRetry: (_) async => _payment(),
      );

      await _pumpHost(
        tester,
        repos: _repos(bookings: bookings, payments: payments),
        booking: _booking(total: 999),
      );

      expect(bookings.calls, 1);
      expect(payments.createCalls, 1);
      expect(find.textContaining('150.000'), findsOneWidget);
      expect(find.textContaining('999'), findsNothing);
    });

    testWidgets('the refresh action is ignored while another request is in '
        'flight', (tester) async {
      final gate = Completer<Payment>();
      final bookings = _FakeBookings((_) async => _booking());
      final payments = _FakePayments(
        onCreate: (_) async => _payment(snapToken: ''),
        onRetry: (_) => gate.future,
      );

      await _pumpHost(
        tester,
        repos: _repos(bookings: bookings, payments: payments),
        booking: _booking(),
      );

      expect(bookings.calls, 1);
      expect(payments.createCalls, 1);

      // Park a retry in flight, then keep tapping the refresh action while
      // it runs: neither the busy flag nor the button may let a second load
      // start alongside it.
      await tester.tap(find.text('Buat Snap Token Baru'));
      await tester.tap(find.text('Periksa Status Pembayaran'));
      await tester.tap(find.text('Periksa Status Pembayaran'));

      expect(payments.retryCalls, 1);
      expect(bookings.calls, 1);
      expect(payments.createCalls, 1);

      gate.complete(_payment(snapToken: 'snap-xyz'));
      await tester.pumpAndSettle();

      expect(bookings.calls, 1);
      expect(payments.createCalls, 1);
      expect(payments.retryCalls, 1);
    });

    testWidgets('a load failure with 422 shows the booking message, not '
        '"Validation failed."', (tester) async {
      final bookings = _FakeBookings((_) async => _booking());
      final payments = _FakePayments(
        onCreate: (_) async => throw const ApiException(
          statusCode: 422,
          message: 'Validation failed.',
          fieldErrors: {'booking': [_deadlineWarning]},
        ),
        onRetry: (_) async => _payment(),
      );

      await _pumpHost(
        tester,
        repos: _repos(bookings: bookings, payments: payments),
        booking: _booking(),
      );

      expect(find.text('Gagal memuat data'), findsOneWidget);
      expect(find.text(_deadlineWarning), findsOneWidget);
      expect(find.text('Validation failed.'), findsNothing);
      expect(find.text('Coba Lagi'), findsOneWidget);
    });
  });

  group('PaymentScreen actions', () {
    testWidgets('a double tap while a retry is in flight issues one retry',
        (tester) async {
      final gate = Completer<Payment>();
      final bookings = _FakeBookings((_) async => _booking());
      final payments = _FakePayments(
        onCreate: (_) async => _payment(snapToken: ''),
        onRetry: (_) => gate.future,
      );

      await _pumpHost(
        tester,
        repos: _repos(bookings: bookings, payments: payments),
        booking: _booking(),
      );

      expect(find.text('Buat Snap Token Baru'), findsOneWidget);

      await tester.tap(find.text('Buat Snap Token Baru'));
      await tester.tap(find.text('Buat Snap Token Baru'));

      expect(payments.retryCalls, 1);

      gate.complete(_payment(snapToken: 'snap-xyz'));
      await tester.pumpAndSettle();

      expect(payments.retryCalls, 1);
      expect(find.text('Snap token berhasil dibuat ulang.'), findsOneWidget);
      expect(find.text('Bayar Sekarang'), findsOneWidget);
    });

    testWidgets('a 422 retry refusal surfaces the booking message',
        (tester) async {
      final bookings = _FakeBookings((_) async => _booking());
      final payments = _FakePayments(
        onCreate: (_) async => _payment(snapToken: ''),
        onRetry: (_) async => throw const ApiException(
          statusCode: 422,
          message: 'Validation failed.',
          fieldErrors: {'booking': [_deadlineWarning]},
        ),
      );

      await _pumpHost(
        tester,
        repos: _repos(bookings: bookings, payments: payments),
        booking: _booking(),
      );

      await tester.tap(find.text('Buat Snap Token Baru'));
      await tester.pumpAndSettle();

      expect(payments.retryCalls, 1);
      expect(find.text(_deadlineWarning), findsOneWidget);
      expect(find.text('Validation failed.'), findsNothing);
    });

    testWidgets('a 429 refusal shows the rate-limit message', (tester) async {
      final bookings = _FakeBookings((_) async => _booking());
      final payments = _FakePayments(
        onCreate: (_) async => _payment(snapToken: ''),
        onRetry: (_) async => throw const ApiException(
          statusCode: 429,
          message: 'Too many requests.',
        ),
      );

      await _pumpHost(
        tester,
        repos: _repos(bookings: bookings, payments: payments),
        booking: _booking(),
      );

      await tester.tap(find.text('Buat Snap Token Baru'));
      await tester.pumpAndSettle();

      expect(
        find.text('Terlalu banyak permintaan. Tunggu beberapa saat lalu coba '
            'lagi.'),
        findsOneWidget,
      );
      expect(find.text('Too many requests.'), findsNothing);
    });

    testWidgets('the payment window comes from the server deadline and never '
        'claims a fixed 15 minutes', (tester) async {
      final bookings = _FakeBookings(
        (_) async => _booking(deadline: DateTime.now().add(const Duration(minutes: 30))),
      );
      final payments = _FakePayments(
        onCreate: (_) async => _payment(),
        onRetry: (_) async => _payment(),
      );

      await _pumpHost(
        tester,
        repos: _repos(bookings: bookings, payments: payments),
        booking: _booking(),
      );

      expect(find.textContaining('Sisa waktu'), findsOneWidget);
      expect(find.textContaining('15 menit'), findsNothing);
    });

    testWidgets('a payment window that already closed hides every pay action',
        (tester) async {
      final bookings = _FakeBookings(
        (_) async => _booking(deadline: DateTime.now().subtract(const Duration(minutes: 1))),
      );
      final payments = _FakePayments(
        onCreate: (_) async => _payment(),
        onRetry: (_) async => _payment(),
      );

      await _pumpHost(
        tester,
        repos: _repos(bookings: bookings, payments: payments),
        booking: _booking(),
      );

      expect(find.text('Bayar Sekarang'), findsNothing);
      expect(find.text('Buat Snap Token Baru'), findsNothing);
      expect(
        find.textContaining('Batas waktu pembayaran sudah lewat'),
        findsWidgets,
      );
      // The status check stays available so the screen can re-sync.
      expect(find.text('Periksa Status Pembayaran'), findsOneWidget);
      expect(payments.retryCalls, 0);
    });

    testWidgets('a terminal payment offers no retry button that would only '
        'be refused', (tester) async {
      final bookings = _FakeBookings((_) async => _booking());
      final payments = _FakePayments(
        onCreate: (_) async => _payment(status: 'expired'),
        onRetry: (_) async => _payment(status: 'expired'),
      );

      await _pumpHost(
        tester,
        repos: _repos(bookings: bookings, payments: payments),
        booking: _booking(),
      );

      expect(find.text('Buat Snap Token Baru'), findsNothing);
      expect(find.text('Bayar Sekarang'), findsNothing);
      expect(find.textContaining('sudah kedaluwarsa'), findsOneWidget);
      expect(payments.retryCalls, 0);
    });

    testWidgets('a settled payment only offers the ticket action',
        (tester) async {
      final bookings = _FakeBookings((_) async => _booking(status: 'confirmed'));
      final payments = _FakePayments(
        onCreate: (_) async => _payment(status: 'paid'),
        onRetry: (_) async => _payment(status: 'paid'),
      );

      await _pumpHost(
        tester,
        repos: _repos(bookings: bookings, payments: payments),
        booking: _booking(),
      );

      expect(find.text('Lihat Tiket'), findsOneWidget);
      expect(find.text('Periksa Status Pembayaran'), findsNothing);
      expect(find.text('Bayar Sekarang'), findsNothing);
      expect(payments.retryCalls, 0);
    });
  });
}
