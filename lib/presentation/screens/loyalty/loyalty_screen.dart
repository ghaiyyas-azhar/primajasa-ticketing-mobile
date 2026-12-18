import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/formatters.dart';
import '../../../core/theme.dart';
import '../../../data/repositories/loyalty_repository.dart';
import '../../widgets/async_view.dart';

/// Loyalty points screen (CONTENT-04 Fase 4).
class LoyaltyScreen extends StatefulWidget {
  const LoyaltyScreen({super.key});

  @override
  State<LoyaltyScreen> createState() => _LoyaltyScreenState();
}

class _LoyaltyScreenState extends State<LoyaltyScreen> {
  late Future<Map<String, dynamic>> _future;

  LoyaltyRepository get _repository =>
      context.read<AppRepositories>().loyalty;

  @override
  void initState() {
    super.initState();
    _future = _repository.fetch();
  }

  void _retry() {
    setState(() {
      _future = _repository.fetch();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Poin Loyalitas')),
      body: AsyncView<Map<String, dynamic>>(
        future: _future,
        onRetry: _retry,
        builder: (context, data) {
          final points = Fmt.count(
            data['loyalty_points'],
            label: 'loyalty_points',
          );
          final totalPaid = Fmt.money(data['total_paid']);
          final count = Fmt.count(
            data['bookings_count'],
            label: 'bookings_count',
          );
          return ListView(
            padding: const EdgeInsets.all(AppTheme.spaceLG),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.spaceXXL),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.stars_rounded,
                        size: 56,
                        color: AppTheme.accent,
                      ),
                      const SizedBox(height: AppTheme.spaceMD),
                      Text(
                        '$points',
                        style: const TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primary,
                        ),
                      ),
                      const SizedBox(height: AppTheme.spaceXS),
                      Text(
                        'Poin Loyalitas Anda',
                        style: AppText.subtitle,
                      ),
                      const SizedBox(height: AppTheme.spaceXXL),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _Stat(label: 'Total Pembayaran', value: 'Rp ${totalPaid.toStringAsFixed(0)}'),
                          _Stat(label: 'Booking Selesai', value: '$count'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.spaceLG),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.spaceLG),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Cara Mendapatkan Poin', style: AppText.title),
                      const SizedBox(height: AppTheme.spaceSM),
                      Text(
                        'Dapatkan poin setiap kali Anda menyelesaikan '
                        'pembayaran tiket bus Primajasa. Poin dapat '
                        'digunakan untuk voucher diskon di pembelian '
                        'selanjutnya.',
                        style: AppText.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: AppText.title),
        const SizedBox(height: AppTheme.spaceXXS),
        Text(label, style: AppText.caption),
      ],
    );
  }
}
