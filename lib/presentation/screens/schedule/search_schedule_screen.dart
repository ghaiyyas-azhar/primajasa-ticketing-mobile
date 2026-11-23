import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app.dart';
import '../../../core/theme.dart';
import 'location_picker_sheet.dart';

/// Ticket search form: pick origin, destination and departure date then
/// navigate to the schedule result list.
class SearchScheduleScreen extends StatefulWidget {
  const SearchScheduleScreen({super.key});

  @override
  State<SearchScheduleScreen> createState() => _SearchScheduleScreenState();
}

class _SearchScheduleScreenState extends State<SearchScheduleScreen> {
  final _dateController = TextEditingController();

  ScheduleSearchQuery _query = const ScheduleSearchQuery();

  @override
  void dispose() {
    _dateController.dispose();
    super.dispose();
  }

  Future<void> _pickOrigin() async {
    final result = await LocationPickerSheet.show(
      context,
      title: 'Pilih Lokasi Asal',
      excludeId: _query.destinationId,
    );
    if (result != null) {
      setState(() {
        _query = _query.copyWith(
          originId: result.locationId,
          originName: result.locationName,
        );
      });
    }
  }

  Future<void> _pickDestination() async {
    final result = await LocationPickerSheet.show(
      context,
      title: 'Pilih Lokasi Tujuan',
      excludeId: _query.originId,
    );
    if (result != null) {
      setState(() {
        _query = _query.copyWith(
          destinationId: result.locationId,
          destinationName: result.locationName,
        );
      });
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _query.departureDate ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (date != null) {
      setState(() => _query = _query.copyWith(departureDate: date));
      _dateController.text =
          '${date.day} ${_monthName(date.month)} ${date.year}';
    }
  }

  void _swap() {
    setState(() {
      _query = ScheduleSearchQuery(
        originId: _query.destinationId,
        originName: _query.destinationName,
        destinationId: _query.originId,
        destinationName: _query.originName,
        departureDate: _query.departureDate,
      );
    });
  }

  bool get _isReady =>
      _query.originId != null && _query.destinationId != null;

  void _search() {
    if (!_isReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih lokasi asal dan tujuan terlebih dahulu.'),
        ),
      );
      return;
    }
    context.pushNamed(
      Routes.scheduleResult,
      extra: _query,
    );
  }

  static String _monthName(int month) {
    const names = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
    ];
    return names[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cari Tiket')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppTheme.spaceXL),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppTheme.spaceXL),
                child: Column(
                  children: [
                    _RouteField(
                      label: 'Dari',
                      value: _query.originName,
                      icon: Icons.trip_origin_rounded,
                      color: const Color(0xFF047857),
                      onTap: _pickOrigin,
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppTheme.spaceXS,
                        ),
                        child: IconButton.filledTonal(
                          onPressed: _swap,
                          icon: const Icon(
                            Icons.swap_vert_rounded,
                            size: 20,
                          ),
                          tooltip: 'Tukar',
                          style: IconButton.styleFrom(
                            backgroundColor: AppTheme.background,
                            foregroundColor: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: AppTheme.spaceMD, thickness: 1),
                    _RouteField(
                      label: 'Ke',
                      value: _query.destinationName,
                      icon: Icons.location_on_rounded,
                      color: AppTheme.primary,
                      onTap: _pickDestination,
                    ),
                    const Divider(height: AppTheme.spaceXXXL),
                    const SizedBox(height: AppTheme.spaceSM),
                    _PenumpangStepper(
                      value: _query.passengerCount,
                      onChanged: (count) => setState(() {
                        _query = _query.copyWith(passengerCount: count);
                      }),
                    ),
                    const Divider(height: AppTheme.spaceXXXL),
                    InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppTheme.spaceSM,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_month_rounded,
                              color: AppTheme.primary,
                              size: 22,
                            ),
                            const SizedBox(width: AppTheme.spaceMD),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Tanggal Berangkat',
                                    style: AppText.caption,
                                  ),
                                  const SizedBox(height: AppTheme.spaceXXS),
                                  Text(
                                    _dateController.text.isEmpty
                                        ? 'Pilih tanggal'
                                        : _dateController.text,
                                    style: AppText.body,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppTheme.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppTheme.spaceXXL),
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _search,
                icon: const Icon(Icons.search_rounded),
                label: const Text('Cari Jadwal'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PenumpangStepper extends StatelessWidget {
  const _PenumpangStepper({
    required this.value,
    required this.onChanged,
  });

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              const Icon(
                Icons.people_alt_outlined,
                color: AppTheme.primary,
                size: 22,
              ),
              const SizedBox(width: AppTheme.spaceMD),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Jumlah Penumpang',
                    style: AppText.caption,
                  ),
                  const SizedBox(height: AppTheme.spaceXXS),
                  Text(
                    '$value Penumpang',
                    style: AppText.body,
                  ),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(
            Icons.remove_circle_outline_rounded,
            color: AppTheme.primary,
          ),
          onPressed: value > 1 ? () => onChanged(value - 1) : null,
        ),
        IconButton(
          icon: const Icon(
            Icons.add_circle_outline_rounded,
            color: AppTheme.primary,
          ),
          onPressed: value < 10 ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}

class _RouteField extends StatelessWidget {
  const _RouteField({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;

  final String? value;

  final IconData icon;

  final Color color;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusMD),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTheme.spaceSM),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: AppTheme.spaceMD),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppText.caption),
                  const SizedBox(height: AppTheme.spaceXXS),
                  Text(
                    value == null || value!.isEmpty
                        ? 'Pilih lokasi'
                        : value!,
                    style: value == null || value!.isEmpty
                        ? AppText.bodySmall
                        : AppText.body,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
