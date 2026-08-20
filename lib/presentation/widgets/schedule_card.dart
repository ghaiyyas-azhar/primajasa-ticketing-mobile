import 'package:flutter/material.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/models/schedule.dart';

/// Compact schedule row used by the search result and home popular routes.
class ScheduleCard extends StatelessWidget {
  const ScheduleCard({super.key, required this.schedule, this.onTap});

  final Schedule schedule;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusLG),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceLG),
          child: Row(
            children: [
              // Time block
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.spaceMD,
                  vertical: AppTheme.spaceSM,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.primaryLight,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSM),
                ),
                child: Column(
                  children: [
                    Text(
                      Fmt.time(schedule.departureTime),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primary,
                      ),
                    ),
                    if (schedule.arrivalTime != null) ...[
                      const SizedBox(height: AppTheme.spaceXXS),
                      Text(
                        Fmt.time(schedule.arrivalTime),
                        style: AppText.caption.copyWith(fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppTheme.spaceMD),
              // Route info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${schedule.originLabel} → ${schedule.destinationLabel}',
                      style: AppText.bodyMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppTheme.spaceXS),
                    Text(
                      schedule.armada?.label ?? 'Bus',
                      style: AppText.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppTheme.spaceXS),
                    Row(
                      children: [
                        Icon(
                          Icons.event_seat_rounded,
                          size: 13,
                          color: schedule.availableSeats > 0
                              ? const Color(0xFF047857)
                              : AppTheme.textSecondary,
                        ),
                        const SizedBox(width: AppTheme.spaceXS),
                        Text(
                          schedule.availableSeats > 0
                              ? '${schedule.availableSeats} kursi'
                              : 'Penuh',
                          style: AppText.caption.copyWith(
                            color: schedule.availableSeats > 0
                                ? const Color(0xFF047857)
                                : AppTheme.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppTheme.spaceSM),
              // Price
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Fmt.idr(schedule.ticketPrice),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppTheme.spaceXXS),
                  Text('/kursi', style: AppText.caption),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
