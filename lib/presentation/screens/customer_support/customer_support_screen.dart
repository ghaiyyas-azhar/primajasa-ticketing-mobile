import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../app.dart';

/// Customer Support screen: FAQ navigation, booking/payment/boarding assistance.
class CustomerSupportScreen extends StatelessWidget {
  const CustomerSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bantuan')),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.spaceMD),
        children: [
          _Section(
            title: 'Bantuan Cepat',
            children: [
              _SupportAction(
                icon: Icons.help_outline,
                title: 'FAQ / Pertanyaan Umum',
                subtitle: 'Cari jawaban untuk pertanyaan umum',
                onTap: () => context.pushNamed(Routes.faq),
              ),
            ],
          ),
          _Section(
            title: 'Bantuan Per Transaksi',
            children: [
              _SupportAction(
                icon: Icons.confirmation_number,
                title: 'Bantuan Pemesanan',
                subtitle: 'Panduan pemesanan tiket dan pembayaran',
                onTap: () => _showNotImplemented(context),
              ),
              _SupportAction(
                icon: Icons.receipt_long,
                title: 'Bantuan Pembayaran',
                subtitle: 'Metode pembayaran dan status transaksi',
                onTap: () => _showNotImplemented(context),
              ),
              _SupportAction(
                icon: Icons.bus_alert,
                title: 'Panduan Keberangkatan',
                subtitle: 'Waktu, tempat, dan proses boarding',
                onTap: () => _showNotImplemented(context),
              ),
            ],
          ),
          _Section(
            title: 'Hubungi Kami',
            children: [
              _ContactMethod(
                icon: Icons.phone,
                title: 'Call Center',
                value: 'Tunggu konfigurasi official',
                onTap: () {},
              ),
              _ContactMethod(
                icon: Icons.whatshot,
                title: 'WhatsApp',
                value: 'Tunggu konfigurasi official',
                onTap: () {},
              ),
              _ContactMethod(
                icon: Icons.email,
                title: 'Email',
                value: 'Tunggu konfigurasi official',
                onTap: () {},
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showNotImplemented(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Fitur ini sedang dalam pengembangan.'),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppText.headline),
        const SizedBox(height: AppTheme.spaceMD),
        ...children,
        const SizedBox(height: AppTheme.spaceMD),
      ],
    );
  }
}

class _SupportAction extends StatelessWidget {
  const _SupportAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppTheme.spaceSM),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.spaceMD),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppTheme.spaceSM),
                decoration: BoxDecoration(
                  color: AppTheme.primaryLight,
                  borderRadius: BorderRadius.circular(AppTheme.radiusSM),
                ),
                child: Icon(icon, color: AppTheme.primary),
              ),
              const SizedBox(width: AppTheme.spaceMD),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.title),
                    Text(
                      subtitle,
                      style: AppText.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppTheme.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactMethod extends StatelessWidget {
  const _ContactMethod({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isActive = value.isNotEmpty && !value.contains('Tunggu');
    return Card(
      margin: const EdgeInsets.only(bottom: AppTheme.spaceSM),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceMD),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(AppTheme.spaceSM),
              decoration: BoxDecoration(
                color: AppTheme.primaryLight,
                borderRadius: BorderRadius.circular(AppTheme.radiusSM),
              ),
              child: Icon(icon, color: isActive ? AppTheme.primary : AppTheme.textSecondary),
            ),
            const SizedBox(width: AppTheme.spaceMD),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.title),
                  Text(
                    value,
                    style: isActive ? AppText.subtitle : AppText.subtitle.copyWith(color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ),
            if (isActive)
              IconButton(
                onPressed: onTap,
                icon: const Icon(Icons.navigate_next_rounded, color: AppTheme.primary),
              ),
          ],
        ),
      ),
    );
  }
}
