import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/theme.dart';
import '../../../data/models/voucher.dart';
import '../../widgets/schedule_card.dart';
import '../../../services/auth_controller.dart';

/// Landing tab: greeting, ticket search CTA, popular routes and active
/// vouchers — all from `GET /api/customer/home`.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<dynamic> _homeFuture;

  @override
  void initState() {
    super.initState();
    _homeFuture = context.read<AppRepositories>().home.fetch();
  }

  void _refresh() {
    setState(() {
      _homeFuture = context.read<AppRepositories>().home.fetch();
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;

    return Scaffold(
      body: SafeArea(
        child: FutureBuilder(
          future: _homeFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const _LoadingHome();
            }
            if (snapshot.hasError) {
              return _ErrorHome(onRetry: _refresh);
            }
            final data = snapshot.data;
            if (data == null) {
              return const _ErrorHome();
            }
            return RefreshIndicator(
              onRefresh: () async {
                _refresh();
              },
              child: ListView(
                padding: const EdgeInsets.only(bottom: AppTheme.spaceXXL),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  _Header(name: user?.name ?? ''),
                  const SizedBox(height: AppTheme.spaceSM),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.spaceXL,
                    ),
                    child: _SearchCta(
                      onTap: () => context.pushNamed(Routes.search),
                    ),
                  ),
                  if (data.popularRoutes.items.isNotEmpty) ...[
                    const _SectionTitle('Rute Populer'),
                    SizedBox(
                      height: 200,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTheme.spaceXL,
                        ),
                        scrollDirection: Axis.horizontal,
                        itemCount: data.popularRoutes.items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: AppTheme.spaceMD),
                        itemBuilder: (context, index) {
                          final schedule =
                              data.popularRoutes.items[index];
                          return SizedBox(
                            width: 300,
                            child: ScheduleCard(
                              schedule: schedule,
                              onTap: () => context.pushNamed(
                                Routes.scheduleDetail,
                                pathParameters: {
                                  'id': '${schedule.scheduleId}',
                                },
                                extra: schedule,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  if (data.activeVouchers.items.isNotEmpty) ...[
                    const _SectionTitle('Voucher Aktif'),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.spaceXL,
                      ),
                      child: Column(
                        children: [
                          for (final voucher
                              in data.activeVouchers.items)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppTheme.spaceMD,
                              ),
                              child: _VoucherCard(voucher: voucher),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (data.popularRoutes.items.isEmpty &&
                      data.activeVouchers.items.isEmpty) ...[
                    const SizedBox(height: AppTheme.spaceHuge),
                    const _EmptyHome(),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.spaceXL,
        AppTheme.spaceXL,
        AppTheme.spaceXL,
        AppTheme.spaceLG,
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppTheme.secondary,
              borderRadius: BorderRadius.circular(AppTheme.radiusLG),
            ),
            // White surface behind the mark: the PNG asset is red artwork
            // on transparency and would vanish on the red container.
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(6),
                child: Image.asset('assets/images/primajasa_mark.png'),
              ),
            ),
          ),
          const SizedBox(width: AppTheme.spaceMD),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Halo, ${name.split(' ').first}',
                  style: AppText.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppTheme.spaceXXS),
                Text(
                  'Mau ke mana hari ini?',
                  style: AppText.subtitle,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchCta extends StatelessWidget {
  const _SearchCta({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.primary,
      borderRadius: BorderRadius.circular(AppTheme.radiusLG),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusLG),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceXL),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(AppTheme.radiusMD),
                ),
                child: const Icon(
                  Icons.search_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: AppTheme.spaceLG),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Cari Tiket Bus',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppTheme.spaceXXS),
                    Text(
                      'Asal → Tujuan · Tanggal',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withValues(alpha: 0.8),
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.spaceXL,
        AppTheme.spaceXXL,
        AppTheme.spaceXL,
        AppTheme.spaceMD,
      ),
      child: Text(title, style: AppText.title),
    );
  }
}

class _VoucherCard extends StatelessWidget {
  const _VoucherCard({required this.voucher});

  final Voucher voucher;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.spaceMD,
                vertical: AppTheme.spaceSM,
              ),
              decoration: BoxDecoration(
                color: AppTheme.accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(AppTheme.radiusSM),
              ),
              child: Text(
                voucher.discountLabel,
                style: const TextStyle(
                  color: Color(0xFF92400E),
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(width: AppTheme.spaceLG),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    voucher.code.toUpperCase(),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      letterSpacing: 1,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppTheme.spaceXXS),
                  Text(
                    () {
                      final expires = voucher.expiredAt;
                      return 'Berlaku s/d ${expires != null ? _dateLabel(expires) : '-'}';
                    }(),
                    style: AppText.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _dateLabel(DateTime value) =>
      '${value.day}/${value.month}/${value.year}';
}

class _EmptyHome extends StatelessWidget {
  const _EmptyHome();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.departure_board_rounded,
            size: 56,
            color: AppTheme.textSecondary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: AppTheme.spaceLG),
          Text(
            'Selamat datang di Primajasa',
            style: AppText.title.copyWith(color: AppTheme.textSecondary),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppTheme.spaceSM),
          Text(
            'Cari tiket bus untuk perjalanan Anda',
            style: AppText.subtitle,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _LoadingHome extends StatelessWidget {
  const _LoadingHome();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: AppTheme.spaceLG),
          Text('Memuat data...', style: AppText.subtitle),
        ],
      ),
    );
  }
}

class _ErrorHome extends StatelessWidget {
  const _ErrorHome({this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceXXXL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 56,
              color: AppTheme.textSecondary,
            ),
            const SizedBox(height: AppTheme.spaceLG),
            Text(
              'Gagal memuat data',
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
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
