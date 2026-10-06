import 'package:flutter_test/flutter_test.dart';

import 'package:primajasa_app/core/api_client.dart';
import 'package:primajasa_app/data/models/seat.dart';

Seat seat({
  required String status,
  String number = '1A',
  bool heldByMe = false,
  String? holdExpiresAt,
}) {
  return Seat.fromJson({
    'seat_id': 1,
    'schedule_id': 10,
    'seat_number': number,
    'seat_status': status,
    'is_held_by_me': heldByMe,
    'hold_expires_at': holdExpiresAt,
  });
}

void main() {
  group('Seat state', () {
    test('parses backend seat map payload', () {
      final s = seat(
        status: 'held',
        heldByMe: true,
        holdExpiresAt: '2026-05-01 08:10:00',
      );

      expect(s.seatId, 1);
      expect(s.scheduleId, 10);
      expect(s.seatNumber, '1A');
      expect(s.isHeld, isTrue);
      expect(s.heldByMe, isTrue);
      expect(s.holdExpiresAt, isNotNull);
    });

    test('defaults to available when the payload omits a status', () {
      final s = Seat.fromJson({'seat_id': 2, 'seat_number': '2A'});

      expect(s.isAvailable, isTrue);
      expect(s.heldByMe, isFalse);
      expect(s.holdExpiresAt, isNull);
      expect(s.holdSecondsLeft, isNull);
    });

    test('booked seat is not available, held, or an active own hold', () {
      final s = seat(status: 'booked');

      expect(s.isBooked, isTrue);
      expect(s.isAvailable, isFalse);
      expect(s.isMyActiveHold, isFalse);
    });
  });

  group('Seat hold ownership', () {
    test('only the owner sees an active hold as its own', () {
      final expiry = DateTime.now()
          .add(const Duration(minutes: 5))
          .toUtc()
          .toIso8601String();

      final mine = seat(
        status: 'held',
        heldByMe: true,
        holdExpiresAt: expiry,
      );
      final theirs = seat(
        status: 'held',
        heldByMe: false,
        holdExpiresAt: expiry,
      );

      expect(mine.isMyActiveHold, isTrue);
      expect(theirs.isMyActiveHold, isFalse);
    });

    test('countdown comes from the backend expiry, not a local default', () {
      final expiry = DateTime.now()
          .add(const Duration(minutes: 3))
          .toUtc()
          .toIso8601String();

      final s = seat(
        status: 'held',
        heldByMe: true,
        holdExpiresAt: expiry,
      );

      final left = s.holdSecondsLeft;

      expect(left, isNotNull);
      expect(left, greaterThan(150));
      expect(left, lessThanOrEqualTo(180));
    });

    test('a lapsed hold is no longer an active own hold', () {
      final s = seat(
        status: 'held',
        heldByMe: true,
        holdExpiresAt: DateTime.now()
            .subtract(const Duration(minutes: 1))
            .toUtc()
            .toIso8601String(),
      );

      expect(s.isHoldLapsed, isTrue);
      expect(s.isMyActiveHold, isFalse);
      expect(s.heldByMe, isTrue);
    });

    test('a lapsed hold reports zero, not a negative countdown', () {
      final s = seat(
        status: 'held',
        heldByMe: true,
        holdExpiresAt: DateTime.now()
            .subtract(const Duration(seconds: 30))
            .toUtc()
            .toIso8601String(),
      );

      expect(s.holdSecondsLeft, 0);
    });

    test('a foreign hold reports no countdown to this customer', () {
      final s = seat(
        status: 'held',
        heldByMe: false,
        holdExpiresAt: DateTime.now()
            .add(const Duration(minutes: 5))
            .toUtc()
            .toIso8601String(),
      );

      expect(s.holdSecondsLeft, isNull);
    });
  });

  group('ApiException classification', () {
    test('identifies seat state conflicts and rate limiting', () {
      const conflict = ApiException(
        message: 'Seat sedang di-hold oleh pelanggan lain.',
        statusCode: 409,
      );
      const rateLimited = ApiException(
        message: 'Too Many Attempts.',
        statusCode: 429,
      );
      const booked = ApiException(
        message: 'Seat sudah dipesan.',
        statusCode: 422,
        fieldErrors: {
          'seat': ['Seat A1 sudah dipesan.'],
        },
      );

      expect(conflict.isConflict, isTrue);
      expect(conflict.isValidation, isFalse);
      expect(rateLimited.isRateLimited, isTrue);
      expect(booked.isValidation, isTrue);
      expect(booked.fieldMessage('seat'), 'Seat A1 sudah dipesan.');
    });
  });
}
