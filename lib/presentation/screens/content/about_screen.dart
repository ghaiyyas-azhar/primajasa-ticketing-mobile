import 'package:flutter/material.dart';

import '../../../core/theme.dart';

/// About screen (CONTENT-03).
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tentang Aplikasi')),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        children: [
          Container(
            padding: const EdgeInsets.all(AppTheme.spaceXXL),
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(AppTheme.radiusLG),
            ),
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Image.asset('assets/images/primajasa_mark.png'),
                ),
                const SizedBox(height: AppTheme.spaceMD),
                Text(
                  'Primajasa Ticketing',
                  style: AppText.headline,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppTheme.spaceXS),
                Text('Versi 1.0.0', style: AppText.caption),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.spaceLG),
          Text('Tentang Primajasa', style: AppText.title),
          const SizedBox(height: AppTheme.spaceSM),
          Text(
            'PT. Primajasa Perdanarayautama adalah perusahaan transportasi '
            'bus antarkota terkemuka di Indonesia yang melayani ratusan rute '
            'di Jawa Barat, DKI Jakarta, dan sekitarnya.',
            style: AppText.bodyMedium,
          ),
          const SizedBox(height: AppTheme.spaceMD),
          Text(
            'Aplikasi Primajasa Ticketing membantu Anda memesan tiket bus '
            'secara online: pilih jadwal, pilih kursi, bayar, dan tunjukkan '
            'QR tiket saat naik bus — tanpa antre di loket.',
            style: AppText.bodyMedium,
          ),
          const SizedBox(height: AppTheme.spaceXL),
          Text('Hubungi Kami', style: AppText.title),
          const SizedBox(height: AppTheme.spaceSM),
          Text(
            'Website: primajasagroup.com\n'
            'Customer Service: 021-800-0000',
            style: AppText.bodyMedium,
          ),
        ],
      ),
    );
  }
}
