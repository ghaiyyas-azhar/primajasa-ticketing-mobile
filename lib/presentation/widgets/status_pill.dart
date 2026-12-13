import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Small colored badge for booking/payment statuses.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    this.backgroundColor,
  });

  factory StatusPill.booking(String status) {
    final (label, color, bg) = _bookingStyle(status);
    return StatusPill(label: label, color: color, backgroundColor: bg);
  }

  factory StatusPill.payment(String status) {
    final (label, color, bg) = _paymentStyle(status);
    return StatusPill(label: label, color: color, backgroundColor: bg);
  }

  final String label;

  final Color color;

  final Color? backgroundColor;

  static (String, Color, Color) _bookingStyle(String status) {
    switch (status) {
      case 'waiting_payment':
      case 'pending':
        return (
          'Menunggu Pembayaran',
          const Color(0xFFB45309),
          const Color(0xFFFEF3C7),
        );
      case 'paid':
        return ('Dibayar', const Color(0xFF047857), const Color(0xFFD1FAE5));
      case 'confirmed':
        return (
          'Terkonfirmasi',
          const Color(0xFF047857),
          const Color(0xFFD1FAE5),
        );
      case 'cancelled':
        return ('Dibatalkan', const Color(0xFFB91C1C), const Color(0xFFFEE2E2));
      case 'expired':
        return (
          'Kedaluwarsa',
          const Color(0xFF6B7280),
          const Color(0xFFF3F4F6),
        );
      case 'refunded':
        return ('Refund', const Color(0xFF6D28D9), const Color(0xFFEDE9FE));
      default:
        return (status, AppTheme.textSecondary, const Color(0xFFF3F4F6));
    }
  }

  static (String, Color, Color) _paymentStyle(String status) {
    switch (status) {
      case 'pending':
        return ('Pending', const Color(0xFFB45309), const Color(0xFFFEF3C7));
      case 'paid':
        return ('Berhasil', const Color(0xFF047857), const Color(0xFFD1FAE5));
      case 'expired':
        return (
          'Kedaluwarsa',
          const Color(0xFF6B7280),
          const Color(0xFFF3F4F6),
        );
      case 'failed':
        return ('Gagal', const Color(0xFFB91C1C), const Color(0xFFFEE2E2));
      case 'cancelled':
        return ('Dibatalkan', const Color(0xFF6B7280), const Color(0xFFF3F4F6));
      case 'refunded':
        return ('Refund', const Color(0xFF6D28D9), const Color(0xFFEDE9FE));
      default:
        return (status, AppTheme.textSecondary, const Color(0xFFF3F4F6));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceMD,
        vertical: AppTheme.spaceXS,
      ),
      decoration: BoxDecoration(
        color: backgroundColor ?? color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
