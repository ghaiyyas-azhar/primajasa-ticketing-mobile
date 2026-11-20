import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/config.dart';
import '../../../core/formatters.dart';
import '../../../core/theme.dart';
import '../../../data/models/schedule.dart';
import '../../widgets/async_view.dart';

/// Schedule detail from `GET /schedules/{id}` with bus info and the
/// "Pilih Kursi" entry point into the seat map.
class ScheduleDetailScreen extends StatefulWidget {
  const ScheduleDetailScreen({
    super.key,
    required this.scheduleId,
    this.schedule,
  });

  final int scheduleId;

  final Schedule? schedule;

  @override
  State<ScheduleDetailScreen> createState() => _ScheduleDetailScreenState();
}

class _ScheduleDetailScreenState extends State<ScheduleDetailScreen> {
  // Held in State (not built inline) so that rebuilding does not re-issue
  // GET /customer/schedules/{id} on every frame, and so onRetry can swap the
  // Future and force the AsyncView to rebuild.
  late Future<Schedule> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Schedule> _load() =>
      context.read<AppRepositories>().schedules.detail(widget.scheduleId);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Jadwal')),
      body: AsyncView<Schedule>(
        future: _future,
        onRetry: () {
          _future = _load();
          setState(() {});
        },
        builder: (context, schedule) {
          final seatsAvailable = schedule.availableSeats > 0;
          return ListView(
            padding: const EdgeInsets.all(AppTheme.spaceLG),
            physics: const BouncingScrollPhysics(),
            children: [
              _RouteHeader(schedule: schedule),
              const SizedBox(height: AppTheme.spaceLG),
              _FacilityCard(schedule: schedule),
              const SizedBox(height: AppTheme.spaceLG),
              _PriceCard(schedule: schedule),
              const SizedBox(height: AppTheme.spaceXXXL),
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: seatsAvailable
                      ? () => context.pushNamed(
                            Routes.seatMap,
                            pathParameters: {
                              'id': '${schedule.scheduleId}',
                            },
                            extra: schedule,
                          )
                      : null,
                  icon: const Icon(Icons.event_seat_rounded, size: 22),
                  label: Text(
                    seatsAvailable
                        ? 'Pilih Kursi (${schedule.availableSeats} tersedia)'
                        : 'Kursi Penuh',
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.spaceXXL),
            ],
          );
        },
      ),
    );
  }
}

class _RouteHeader extends StatelessWidget {
  const _RouteHeader({required this.schedule});

  final Schedule schedule;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceXL),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              schedule.departureTime == null
                  ? '-'
                  : Fmt.date(schedule.departureTime),
              style: AppText.subtitle,
            ),
            const SizedBox(height: AppTheme.spaceXL),
            Row(
              children: [
                _TimeColumn(
                  time: Fmt.time(schedule.departureTime),
                  label: 'Berangkat',
                ),
                const SizedBox(width: AppTheme.spaceMD),
                Expanded(child: _RouteLine()),
                const SizedBox(width: AppTheme.spaceMD),
                _TimeColumn(
                  time: Fmt.time(schedule.arrivalTime),
                  label: 'Tiba',
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spaceXL),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    schedule.originLabel,
                    style: AppText.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(
                  child: Text(
                    schedule.destinationLabel,
                    textAlign: TextAlign.end,
                    style: AppText.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

class _TimeColumn extends StatelessWidget {
  const _TimeColumn({required this.time, required this.label});

  final String time;

  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          time,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppTheme.primary,
          ),
        ),
        const SizedBox(height: AppTheme.spaceXXS),
        Text(label, style: AppText.caption),
      ],
    );
  }
}

class _RouteLine extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1.5,
            color: AppTheme.border,
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: AppTheme.spaceSM),
          padding: const EdgeInsets.all(AppTheme.spaceXS),
          decoration: BoxDecoration(
            color: AppTheme.primaryLight,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.directions_bus_filled_rounded,
            size: 16,
            color: AppTheme.primary,
          ),
        ),
        Expanded(
          child: Container(
            height: 1.5,
            color: AppTheme.border,
          ),
        ),
      ],
    );
  }
}

class _FacilityCard extends StatelessWidget {
  const _FacilityCard({required this.schedule});

  final Schedule schedule;

  @override
  Widget build(BuildContext context) {
    final type = schedule.armada?.typeArmada;
    final facilities = type?.facilities ?? const <String>[];
    final fotoBus = type?.fotoBus;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (fotoBus != null && fotoBus.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.network(
                    AppConfig.storageUrl(fotoBus),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: AppTheme.background,
                      child: const Icon(
                        Icons.directions_bus_filled_rounded,
                        size: 48,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.spaceLG),
            ],
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppTheme.spaceMD),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSM),
                  ),
                  child: const Icon(
                    Icons.directions_bus_filled_rounded,
                    color: AppTheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppTheme.spaceMD),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        schedule.armada?.label ?? 'Bus',
                        style: AppText.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (type != null && type.name.isNotEmpty) ...[
                        const SizedBox(height: AppTheme.spaceXXS),
                        Text(
                          'Tipe: ${type.name}',
                          style: AppText.caption,
                        ),
                      ],
                      if (schedule.armada != null) ...[
                        const SizedBox(height: AppTheme.spaceXXS),
                        Text(
                          schedule.armada!.licensePlate,
                          style: AppText.caption,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (schedule.route?.serviceClass != null &&
                schedule.route!.serviceClass!.isNotEmpty) ...[
              const SizedBox(height: AppTheme.spaceMD),
              Row(
                children: [
                  Icon(
                    Icons.star_outline_rounded,
                    size: 16,
                    color: AppTheme.textSecondary,
                  ),
                  const SizedBox(width: AppTheme.spaceXS),
                  Text(
                    'Kelas: ${schedule.route!.serviceClass}',
                    style: AppText.caption,
                  ),
                ],
              ),
            ],
            if (facilities.isNotEmpty) ...[
              const Divider(height: AppTheme.spaceXXL),
              Wrap(
                spacing: AppTheme.spaceSM,
                runSpacing: AppTheme.spaceSM,
                children: [
                  for (final facility in facilities)
                    _FacilityChip(label: facility),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FacilityChip extends StatelessWidget {
  const _FacilityChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceMD,
        vertical: AppTheme.spaceSM,
      ),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(AppTheme.radiusSM),
      ),
      child: Text(label, style: AppText.caption),
    );
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.schedule});

  final Schedule schedule;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Harga Tiket', style: AppText.body),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  Fmt.idr(schedule.ticketPrice),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(height: AppTheme.spaceXXS),
                Text(
                  '${schedule.availableSeats} kursi tersedia',
                  style: AppText.caption,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
