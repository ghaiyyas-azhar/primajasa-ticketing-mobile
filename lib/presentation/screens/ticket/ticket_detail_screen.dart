import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/formatters.dart';
import '../../../core/theme.dart';
import '../../../data/models/booking.dart';
import '../../../data/models/passenger.dart';
import '../../../data/models/schedule.dart';
import '../../widgets/async_view.dart';

/// Full ticket detail (`GET /tickets/{booking}`) with QR action.
class TicketDetailScreen extends StatelessWidget {
  const TicketDetailScreen({super.key, required this.bookingId});

  final int bookingId;

  @override
  Widget build(BuildContext context) {
    final repos = context.read<AppRepositories>();
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Tiket')),
      body: AsyncView<Booking>(
        future: repos.tickets.detail(bookingId),
        onRetry: () => repos.tickets.detail(bookingId),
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
                      Text(
                        booking.bookingCode,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: AppTheme.spaceXS),
                      Text(
                        booking.isConfirmed
                            ? 'Tiket Terkonfirmasi'
                            : 'Tiket Aktif',
                        style: AppText.caption,
                      ),
                      const SizedBox(height: AppTheme.spaceLG),
                      if (schedule != null) _TripCard(schedule: schedule),
                      const SizedBox(height: AppTheme.spaceLG),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton.icon(
                          // Replace, not push: Back from the QR screen must
                          // land on Booking Detail (the screen that opened
                          // this ticket), not sit one extra hop deeper.
                          onPressed: () => context.pushReplacementNamed(
                            Routes.qrTicket,
                            pathParameters: {'id': '${booking.bookingId}'},
                          ),
                          icon: const Icon(Icons.qr_code_2_rounded),
                          label: const Text('Tampilkan QR'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.spaceLG),
              if (booking.passengers != null && booking.passengers!.isNotEmpty)
                _PassengersCard(passengers: booking.passengers!),
            ],
          );
        },
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({required this.schedule});

  final Schedule schedule;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceLG),
      decoration: BoxDecoration(
        color: AppTheme.primaryLight,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(Fmt.time(schedule.departureTime), style: AppText.title),
                    const SizedBox(height: AppTheme.spaceXXS),
                    Text(
                      schedule.originLabel,
                      style: AppText.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppTheme.spaceSM),
                child: Icon(Icons.directions_bus_rounded,
                    size: 28, color: AppTheme.primary),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(Fmt.time(schedule.arrivalTime), style: AppText.title),
                    const SizedBox(height: AppTheme.spaceXXS),
                    Text(
                      schedule.destinationLabel,
                      style: AppText.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppTheme.spaceMD),
            child: Divider(height: 1, color: AppTheme.border),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Tanggal Berangkat', style: AppText.body),
              Text(Fmt.date(schedule.departureTime), style: AppText.subtitle),
            ],
          ),
          const SizedBox(height: AppTheme.spaceSM),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Armada', style: AppText.body),
              Text(
                schedule.armada?.licensePlate ?? '-',
                style: AppText.subtitle,
              ),
            ],
          ),
          const SizedBox(height: AppTheme.spaceSM),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Harga', style: AppText.body),
              Text(
                Fmt.idr(schedule.ticketPrice),
                style: AppText.bodyMedium,
              ),
            ],
          ),
        ],
      ),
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
              if (i > 0) const Divider(height: AppTheme.spaceLG),
              _PassengerInfo(passenger: passengers[i], index: i + 1),
            ],
          ],
        ),
      ),
    );
  }
}

class _PassengerInfo extends StatelessWidget {
  const _PassengerInfo({required this.passenger, required this.index});

  final Passenger passenger;

  final int index;

  @override
  Widget build(BuildContext context) {
    final name = passenger.fullName;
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
          child: Text(
            name,
            style: AppText.bodyMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
