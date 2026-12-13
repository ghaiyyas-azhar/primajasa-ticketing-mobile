import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/api_client.dart';
import '../../../core/formatters.dart';
import '../../../core/theme.dart';
import '../../../data/models/booking.dart';
import '../../../data/models/passenger.dart';
import '../../../data/models/schedule.dart';
import '../../widgets/async_view.dart';
import '../../widgets/status_pill.dart';

/// Full booking detail (`GET /bookings/{booking}`) for non-ticket bookings:
/// payment continuation for `waiting_payment` and cancellation.
class BookingDetailScreen extends StatefulWidget {
  const BookingDetailScreen({super.key, required this.bookingId});

  final int bookingId;

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  bool _cancelling = false;

  // Held in State (not built inline) so that the _cancelling setStates do not
  // re-issue GET /customer/bookings/{id} and swap the body for a spinner, and
  // so onRetry can swap the Future and force the AsyncView to rebuild.
  late Future<Booking> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Booking> _load() =>
      context.read<AppRepositories>().bookings.detail(widget.bookingId);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Booking')),
      body: AsyncView<Booking>(
        future: _future,
        onRetry: () => setState(() => _future = _load()),
        builder: (context, booking) {
          final schedule = booking.schedule;
          return ListView(
            padding: const EdgeInsets.all(AppTheme.spaceLG),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.spaceLG),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            booking.bookingCode,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const Spacer(),
                          StatusPill.booking(booking.bookingStatus),
                        ],
                      ),
                      if (schedule != null) ...[
                        const Divider(height: AppTheme.spaceXXL),
                        _TripHeader(schedule: schedule),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.spaceLG),
              if (booking.passengers != null && booking.passengers!.isNotEmpty)
                _PassengersCard(passengers: booking.passengers!),
              const SizedBox(height: AppTheme.spaceLG),
              _PriceCard(booking: booking),
              const SizedBox(height: AppTheme.spaceXXL),
              if (booking.isWaitingPayment)
                SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: () => context.pushNamed(
                      Routes.payment,
                      pathParameters: {'id': '${booking.bookingId}'},
                    ),
                    icon: const Icon(Icons.payment_rounded),
                    label: const Text('Lanjutkan Pembayaran'),
                  ),
                ),
              if (booking.isWaitingPayment) ...[
                const SizedBox(height: AppTheme.spaceMD),
                SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: _cancelling ? null : () => _cancel(booking),
                    icon: const Icon(Icons.cancel_outlined),
                    label: Text(
                      _cancelling ? 'Membatalkan…' : 'Batalkan Booking',
                    ),
                  ),
                ),
              ],
              if (booking.hasTicket)
                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: () => context.pushReplacementNamed(
                      Routes.ticketDetail,
                      pathParameters: {'id': '${booking.bookingId}'},
                    ),
                    icon: const Icon(Icons.confirmation_number_rounded),
                    label: const Text('Lihat Tiket'),
                  ),
                ),
              if (booking.bookingStatus == 'completed') ...[
                const SizedBox(height: AppTheme.spaceMD),
                SizedBox(
                  height: 52,
                  child: OutlinedButton.icon(
                    onPressed: () => context.pushNamed(
                      Routes.rating,
                      pathParameters: {'id': '${booking.bookingId}'},
                      extra: booking,
                    ),
                    icon: const Icon(Icons.star_rate_rounded),
                    label: const Text('Beri Rating Perjalanan'),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _cancel(Booking booking) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Batalkan Booking?'),
        content: const Text(
          'Booking akan dibatalkan dan kursi dilepaskan kembali. '
          'Tindakan ini tidak dapat dibatalkan.',
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusLG),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final repos = context.read<AppRepositories>();
    setState(() => _cancelling = true);
    try {
      await repos.bookings.cancel(booking.bookingId);
      if (!mounted) return;
      setState(() => _cancelling = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Booking dibatalkan.')),
      );
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _cancelling = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }
}

class _TripHeader extends StatelessWidget {
  const _TripHeader({required this.schedule});

  final Schedule schedule;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                schedule.originLabel,
                style: AppText.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppTheme.spaceXXS),
              Text(
                Fmt.time(schedule.departureTime),
                style: AppText.caption,
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppTheme.spaceSM),
          child: Icon(
            Icons.arrow_forward_rounded,
            size: 16,
            color: AppTheme.textSecondary,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                schedule.destinationLabel,
                style: AppText.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppTheme.spaceXXS),
              Text(
                Fmt.time(schedule.arrivalTime),
                style: AppText.caption,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PassengersCard extends StatelessWidget {
  const _PassengersCard({required this.passengers});

  final List<Passenger> passengers;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Penumpang', style: AppText.title),
            const SizedBox(height: AppTheme.spaceMD),
            for (var i = 0; i < passengers.length; i++) ...[
              if (i > 0) const Divider(height: AppTheme.spaceXL),
              _PassengerRow(index: i + 1, passenger: passengers[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _PassengerRow extends StatelessWidget {
  const _PassengerRow({required this.index, required this.passenger});

  final int index;

  final Passenger passenger;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: AppTheme.primaryLight,
          child: Text(
            '$index',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.primary,
            ),
          ),
        ),
        const SizedBox(width: AppTheme.spaceMD),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                passenger.fullName,
                style: AppText.bodyMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                '${passenger.email} · ${passenger.phone}',
                style: AppText.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          children: [
            _PriceRow('Subtotal', Fmt.idr(booking.subtotal)),
            if (booking.discountAmount > 0) ...[
              const Divider(height: AppTheme.spaceLG),
              _PriceRow(
                'Diskon Voucher',
                '-${Fmt.idr(booking.discountAmount)}',
              ),
            ],
            const Divider(height: AppTheme.spaceLG),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Total', style: AppText.title),
                Text(
                  Fmt.idr(booking.totalPrice),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow(this.label, this.value);

  final String label;

  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceXS),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppText.body),
          Text(value, style: AppText.bodyMedium),
        ],
      ),
    );
  }
}
