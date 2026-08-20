import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/api_client.dart';
import '../../../core/theme.dart';
import '../../../data/models/booking.dart';
import '../../widgets/booking_card.dart';

enum _StatusFilter {
  all('Semua'),
  waitingPayment('Menunggu Bayar'),
  confirmed('Terkonfirmasi'),
  cancelled('Dibatalkan');

  const _StatusFilter(this.label);
  final String label;
}

/// Booking history list (`GET /bookings/history`).
///
/// The endpoint returns all historical bookings. Client-side status filtering
/// is provided via chip bar for quick browsing.
class BookingHistoryScreen extends StatefulWidget {
  const BookingHistoryScreen({super.key});

  @override
  State<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends State<BookingHistoryScreen> {
  List<Booking> _allItems = [];

  bool _initialLoading = true;

  Object? _error;

  _StatusFilter _activeFilter = _StatusFilter.all;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _initialLoading = true;
      _error = null;
      _allItems = [];
    });
    try {
      final page =
          await context.read<AppRepositories>().bookings.history();
      if (!mounted) return;
      setState(() {
        _allItems = page.items;
        _initialLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _initialLoading = false;
      });
    }
  }

  List<Booking> get _filteredItems {
    if (_activeFilter == _StatusFilter.all) return _allItems;
    final statusMap = {
      _StatusFilter.waitingPayment: 'waiting_payment',
      _StatusFilter.confirmed: 'confirmed',
      _StatusFilter.cancelled: 'cancelled',
    };
    final status = statusMap[_activeFilter];
    if (status == null) return _allItems;
    return _allItems.where((b) => b.bookingStatus == status).toList();
  }

  int _countFor(_StatusFilter filter) {
    if (filter == _StatusFilter.all) return _allItems.length;
    final statusMap = {
      _StatusFilter.waitingPayment: 'waiting_payment',
      _StatusFilter.confirmed: 'confirmed',
      _StatusFilter.cancelled: 'cancelled',
    };
    final status = statusMap[filter];
    if (status == null) return _allItems.length;
    return _allItems.where((b) => b.bookingStatus == status).length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Booking')),
      body: _initialLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _HistoryError(error: _error, onRetry: _reload)
              : RefreshIndicator(
                  onRefresh: () async => _reload(),
                  child: _allItems.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 120),
                            _EmptyHistory(),
                          ],
                        )
                      : _buildWithFilters(),
                ),
    );
  }

  Widget _buildWithFilters() {
    final displayItems = _filteredItems;
    return Column(
      children: [
        // Filter chips bar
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
          child: SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _StatusFilter.values.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(width: AppTheme.spaceSM),
              itemBuilder: (context, index) {
                final filter = _StatusFilter.values[index];
                final isActive = filter == _activeFilter;
                final count = _countFor(filter);
                return ChoiceChip(
                  label: Text('${filter.label} ($count)'),
                  selected: isActive,
                  onSelected: (_) =>
                      setState(() => _activeFilter = filter),
                  selectedColor: AppTheme.primary,
                  labelStyle: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isActive ? Colors.white : AppTheme.textPrimary,
                  ),
                  backgroundColor: AppTheme.primaryLight,
                  checkmarkColor: Colors.white,
                  side: BorderSide(
                    color:
                        isActive ? AppTheme.primary : AppTheme.border,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(AppTheme.radiusFull),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spaceMD,
                  ),
                );
              },
            ),
          ),
        ),
        // Booking list
        Expanded(
          child: displayItems.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [
                    SizedBox(height: 80),
                    Padding(
                      padding:
                          EdgeInsets.all(AppTheme.spaceXXXL),
                      child: Column(
                        children: [
                          Icon(
                            Icons.filter_list_off_rounded,
                            size: 48,
                            color: AppTheme.textSecondary,
                          ),
                          SizedBox(height: AppTheme.spaceLG),
                          Text(
                            'Tidak ada booking dengan filter ini',
                            style: AppText.title,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppTheme.spaceLG),
                  itemCount: displayItems.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppTheme.spaceMD),
                  itemBuilder: (context, index) {
                    final booking = displayItems[index];
                    return BookingCard(
                      booking: booking,
                      onTap: () => context.pushNamed(
                        Routes.bookingDetail,
                        pathParameters: {
                          'id': '${booking.bookingId}',
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _HistoryError extends StatelessWidget {
  const _HistoryError({required this.error, this.onRetry});

  final Object? error;

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    String message() {
      if (error is ApiException) {
        return (error as ApiException).message;
      }
      return 'Gagal memuat riwayat booking.';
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
                message(),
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

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: const BoxDecoration(
            color: AppTheme.primaryLight,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.history_rounded,
            size: 40,
            color: AppTheme.primary,
          ),
        ),
        const SizedBox(height: AppTheme.spaceXXL),
        const Text('Belum ada riwayat booking', style: AppText.title),
        const SizedBox(height: AppTheme.spaceSM),
        const Text(
          'Semua riwayat pemesanan akan muncul di sini.',
          style: AppText.subtitle,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppTheme.spaceXXL),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: () => context.goNamed(Routes.home),
            icon: const Icon(Icons.search_rounded),
            label: const Text('Cari Jadwal'),
          ),
        ),
      ],
    );
  }
}
