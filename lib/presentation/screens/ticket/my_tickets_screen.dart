import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/api_client.dart';
import '../../../core/theme.dart';
import '../../../data/models/booking.dart';
import '../../widgets/booking_card.dart';

/// "My Tickets" — shows both unpaid bookings and active tickets.
///
/// Uses `GET /customer/bookings` (all statuses) then filters client-side
/// into two tabs: "Belum Bayar" and "Tiket Aktif".
class MyTicketsScreen extends StatefulWidget {
  const MyTicketsScreen({super.key});

  @override
  State<MyTicketsScreen> createState() => _MyTicketsScreenState();
}

class _MyTicketsScreenState extends State<MyTicketsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  List<Booking> _allItems = [];
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _reload();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repos = context.read<AppRepositories>();
      // Fetch all bookings (no status filter) so we can split into tabs
      final page = await repos.bookings.list(perPage: 50);
      if (!mounted) return;
      setState(() {
        _allItems = page.items;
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

  List<Booking> get _unpaidBookings => _allItems
      .where((b) => b.isWaitingPayment || b.isExpired)
      .toList();

  List<Booking> get _activeTickets =>
      _allItems.where((b) => b.hasTicket).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tiket Saya'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.primary,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.primary,
          indicatorWeight: 3,
          labelStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          tabs: [
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.payment_rounded, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    _loading
                        ? 'Belum Bayar'
                        : 'Belum Bayar (${_unpaidBookings.length})',
                  ),
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.confirmation_number_rounded,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _loading
                        ? 'Tiket Aktif'
                        : 'Tiket Aktif (${_activeTickets.length})',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppTheme.spaceXXXL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: AppTheme.spaceLG),
              Text('Memuat tiket...', style: AppText.subtitle),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return _TicketError(error: _error, onRetry: _reload);
    }

    return TabBarView(
      controller: _tabController,
      children: [
        // Tab 1: Belum Bayar
        _UnpaidList(items: _unpaidBookings, onRefresh: _reload),
        // Tab 2: Tiket Aktif
        _ActiveTicketList(items: _activeTickets, onRefresh: _reload),
      ],
    );
  }
}

class _UnpaidList extends StatelessWidget {
  const _UnpaidList({required this.items, required this.onRefresh});

  final List<Booking> items;

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async => onRefresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 120),
            Padding(
              padding: EdgeInsets.all(AppTheme.spaceXXXL),
              child: Column(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 56,
                    color: AppTheme.textSecondary,
                  ),
                  SizedBox(height: AppTheme.spaceLG),
                  Text('Tidak ada booking menunggu bayar',
                      style: AppText.title),
                  SizedBox(height: AppTheme.spaceSM),
                  Text(
                    'Semua booking sudah lunas atau dibatalkan.',
                    style: AppText.subtitle,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        itemCount: items.length,
        separatorBuilder: (_, _) =>
            const SizedBox(height: AppTheme.spaceMD),
        itemBuilder: (context, index) {
          final booking = items[index];
          return BookingCard(
            booking: booking,
            onTap: () => context.pushNamed(
              Routes.bookingDetail,
              pathParameters: {'id': '${booking.bookingId}'},
            ),
          );
        },
      ),
    );
  }
}

class _ActiveTicketList extends StatelessWidget {
  const _ActiveTicketList({required this.items, required this.onRefresh});

  final List<Booking> items;

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async => onRefresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 120),
            Padding(
              padding: const EdgeInsets.all(AppTheme.spaceXXXL),
              child: Column(
                children: [
                  const Icon(
                    Icons.confirmation_number_outlined,
                    size: 56,
                    color: AppTheme.textSecondary,
                  ),
                  const SizedBox(height: AppTheme.spaceLG),
                  const Text('Belum ada tiket aktif', style: AppText.title),
                  const SizedBox(height: AppTheme.spaceSM),
                  const Text(
                    'Pesan tiket perjalanan dan tiket akan muncul di sini.',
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
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        itemCount: items.length,
        separatorBuilder: (_, _) =>
            const SizedBox(height: AppTheme.spaceMD),
        itemBuilder: (context, index) {
          final booking = items[index];
          return BookingCard(
            booking: booking,
            onTap: () => context.pushNamed(
              Routes.ticketDetail,
              pathParameters: {'id': '${booking.bookingId}'},
            ),
          );
        },
      ),
    );
  }
}

class _TicketError extends StatelessWidget {
  const _TicketError({required this.error, this.onRetry});

  final Object? error;

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    String message() {
      if (error is ApiException) {
        return (error as ApiException).message;
      }
      return 'Gagal memuat tiket.';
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
