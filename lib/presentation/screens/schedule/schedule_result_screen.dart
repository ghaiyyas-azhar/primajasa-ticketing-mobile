import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/api_client.dart';
import '../../../core/theme.dart';
import '../../../data/models/schedule.dart';
import '../../widgets/schedule_card.dart';

enum _SortOption {
  departureEarly('Berangkat Paling Awal', Icons.schedule_outlined),
  departureLate('Berangkat Paling Akhir', Icons.schedule),
  priceLow('Harga Terendah', Icons.attach_money_rounded),
  priceHigh('Harga Tertinggi', Icons.attach_money_rounded),
  seatMost('Kursi Paling Banyak', Icons.event_seat_rounded);

  const _SortOption(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Results of a schedule search (`GET /schedules?origin=…&destination=…`).
class ScheduleResultScreen extends StatefulWidget {
  const ScheduleResultScreen({super.key, required this.query});

  final ScheduleSearchQuery query;

  @override
  State<ScheduleResultScreen> createState() => _ScheduleResultScreenState();
}

class _ScheduleResultScreenState extends State<ScheduleResultScreen> {
  List<Schedule> _items = [];

  bool _loading = true;

  Object? _error;

  int _page = 1;

  bool _hasMore = false;

  bool _loadingMore = false;

  _SortOption _sortOption = _SortOption.departureEarly;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final repos = context.read<AppRepositories>();
    setState(() {
      _loading = true;
      _error = null;
      _items = [];
      _page = 1;
    });
    try {
      final page = await repos.schedules.search(
        originLocationId: widget.query.originId,
        destinationLocationId: widget.query.destinationId,
        departureDate: widget.query.departureDateYmd,
        perPage: 10,
      );
      if (!mounted) return;
      setState(() {
        _items = page.items;
        _page = page.currentPage;
        _hasMore = page.hasMore;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    final repos = context.read<AppRepositories>();
    setState(() => _loadingMore = true);
    try {
      final page = await repos.schedules.search(
        originLocationId: widget.query.originId,
        destinationLocationId: widget.query.destinationId,
        departureDate: widget.query.departureDateYmd,
        perPage: 10,
        page: _page + 1,
      );
      if (!mounted) return;
      setState(() {
        _items = [..._items, ...page.items];
        _page = page.currentPage;
        _hasMore = page.hasMore;
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  List<Schedule> get _sortedItems {
    final sorted = List<Schedule>.from(_items);
    switch (_sortOption) {
      case _SortOption.departureEarly:
        sorted.sort((a, b) {
          final aTime = a.departureTime;
          final bTime = b.departureTime;
          if (aTime == null && bTime == null) return 0;
          if (aTime == null) return 1;
          if (bTime == null) return -1;
          return aTime.compareTo(bTime);
        });
      case _SortOption.departureLate:
        sorted.sort((a, b) {
          final aTime = a.departureTime;
          final bTime = b.departureTime;
          if (aTime == null && bTime == null) return 0;
          if (aTime == null) return 1;
          if (bTime == null) return -1;
          return bTime.compareTo(aTime);
        });
      case _SortOption.priceLow:
        sorted.sort((a, b) => a.ticketPrice.compareTo(b.ticketPrice));
      case _SortOption.priceHigh:
        sorted.sort((a, b) => b.ticketPrice.compareTo(a.ticketPrice));
      case _SortOption.seatMost:
        sorted.sort(
          (a, b) => b.availableSeats.compareTo(a.availableSeats),
        );
    }
    return sorted;
  }

  void _showSortSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusXXL),
        ),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(AppTheme.spaceXL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.border,
                  borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                ),
              ),
            ),
            const SizedBox(height: AppTheme.spaceLG),
            const Text('Urutkan', style: AppText.title),
            const SizedBox(height: AppTheme.spaceMD),
            for (final option in _SortOption.values)
              ListTile(
                leading: Icon(
                  option.icon,
                  color:
                      option == _sortOption ? AppTheme.primary : null,
                ),
                title: Text(option.label, style: AppText.body),
                trailing: option == _sortOption
                    ? const Icon(
                        Icons.check_circle_rounded,
                        color: AppTheme.primary,
                        size: 20,
                      )
                    : null,
                onTap: () {
                  setState(() => _sortOption = option);
                  Navigator.of(context).pop();
                },
                contentPadding: EdgeInsets.zero,
                dense: true,
              ),
            const SizedBox(height: AppTheme.spaceMD),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = _buildSummary();
    final displayItems = _loading ? <Schedule>[] : _sortedItems;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hasil Pencarian'),
        bottom: summary.isNotEmpty
            ? PreferredSize(
                preferredSize: const Size.fromHeight(32),
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: AppTheme.spaceXL,
                    right: AppTheme.spaceXL,
                    bottom: AppTheme.spaceSM,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      summary,
                      style: AppText.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              )
            : null,
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: _buildBody(displayItems),
      ),
    );
  }

  String _buildSummary() {
    final parts = <String>[];
    if (widget.query.originName != null) {
      parts.add(widget.query.originName!);
    }
    if (widget.query.destinationName != null) {
      if (parts.isNotEmpty) parts.add(' → ');
      parts.add(widget.query.destinationName!);
    }
    if (widget.query.departureDateYmd != null) {
      if (parts.isNotEmpty) parts.add(' · ');
      parts.add(widget.query.departureDateYmd!);
    }
    return parts.join();
  }

  Widget _buildBody(List<Schedule> displayItems) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppTheme.spaceXXXL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: AppTheme.spaceLG),
              Text('Mencari jadwal...', style: AppText.subtitle),
            ],
          ),
        ),
      );
    }
    if (_error != null) {
      return _ResultError(error: _error, onRetry: _reload);
    }
    if (displayItems.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 120),
          Padding(
            padding: EdgeInsets.all(AppTheme.spaceXXXL),
            child: Column(
              children: [
                Icon(
                  Icons.search_off_rounded,
                  size: 56,
                  color: AppTheme.textSecondary,
                ),
                SizedBox(height: AppTheme.spaceLG),
                Text('Jadwal tidak ditemukan', style: AppText.title),
                SizedBox(height: AppTheme.spaceSM),
                Text(
                  'Coba ubah lokasi atau tanggal keberangkatan.',
                  style: AppText.subtitle,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        // Sort bar
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spaceLG,
            vertical: AppTheme.spaceMD,
          ),
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            border: Border(
              bottom: BorderSide(color: AppTheme.border, width: 0.5),
            ),
          ),
          child: Row(
            children: [
              Text(
                '${displayItems.length} jadwal',
                style: AppText.caption.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: _showSortSheet,
                borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spaceMD,
                    vertical: AppTheme.spaceSM,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius:
                        BorderRadius.circular(AppTheme.radiusFull),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _sortOption.icon,
                        size: 16,
                        color: AppTheme.primary,
                      ),
                      const SizedBox(width: AppTheme.spaceXS),
                      Text(
                        _sortOption.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        // Schedule list
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.metrics.pixels >=
                  notification.metrics.maxScrollExtent - 200) {
                _loadMore();
              }
              return false;
            },
            child: ListView.separated(
              padding: const EdgeInsets.all(AppTheme.spaceLG),
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: displayItems.length + (_loadingMore ? 1 : 0),
              separatorBuilder: (_, _) =>
                  const SizedBox(height: AppTheme.spaceMD),
              itemBuilder: (context, index) {
                if (index >= displayItems.length) {
                  return const Padding(
                    padding: EdgeInsets.all(AppTheme.spaceLG),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final schedule = displayItems[index];
                return ScheduleCard(
                  schedule: schedule,
                  onTap: () => context.pushNamed(
                    Routes.scheduleDetail,
                    pathParameters: {
                      'id': '${schedule.scheduleId}',
                    },
                    extra: schedule,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _ResultError extends StatelessWidget {
  const _ResultError({required this.error, this.onRetry});

  final Object? error;

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    String errorMessage() {
      if (error is ApiException) {
        final apiErr = error as ApiException;
        if (apiErr.isNotFound) return 'Jadwal tidak ditemukan.';
        return apiErr.message;
      }
      return 'Gagal memuat jadwal.';
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 120),
        Padding(
          padding: const EdgeInsets.all(AppTheme.spaceXXXL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppTheme.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  size: 36,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: AppTheme.spaceXL),
              Text(
                errorMessage(),
                style: AppText.title,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppTheme.spaceSM),
              Text(
                'Periksa koneksi internet dan coba lagi.',
                style: AppText.subtitle,
                textAlign: TextAlign.center,
              ),
              if (onRetry != null) ...[
                const SizedBox(height: AppTheme.spaceXXL),
                SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                    label: const Text('Coba Lagi'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
