import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme.dart';

/// Customer support contact screen (CONTENT-02).
///
/// Phone / WhatsApp / email values below follow the numbers currently
/// published by Primajasa; update them here if the official channels
/// change.
class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});

  // TODO: confirm official WhatsApp and email with Primajasa.
  static const _phoneDisplay = '021-800-0000';
  static const _phoneUri = 'tel:+62218000000';
  static const _whatsappDisplay = '+62 812-0000-0000';
  static const _whatsappUri = 'https://wa.me/628120000000';
  static const _emailDisplay = 'cs@primajasa.com';
  static const _emailUri = 'mailto:cs@primajasa.com';

  Future<void> _launch(String uri) async {
    final url = Uri.parse(uri);
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      throw 'Tidak dapat membuka $uri';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kontak Dukungan')),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.spaceLG),
        children: [
          Container(
            padding: const EdgeInsets.all(AppTheme.spaceLG),
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(AppTheme.radiusMD),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.support_agent_rounded,
                  color: AppTheme.primary,
                  size: 32,
                ),
                const SizedBox(width: AppTheme.spaceMD),
                Expanded(
                  child: Text(
                    'Tim layanan pelanggan Primajasa siap membantu Anda '
                    'setiap hari pukul 06.00 - 22.00 WIB.',
                    style: AppText.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.spaceLG),
          Text('Kontak dukungan', style: AppText.title),
          const SizedBox(height: AppTheme.spaceMD),
          _ContactTile(
            icon: Icons.phone_rounded,
            label: 'Telepon',
            value: _phoneDisplay,
            onTap: () => _launch(_phoneUri),
          ),
          _ContactTile(
            icon: Icons.chat_rounded,
            label: 'WhatsApp',
            value: _whatsappDisplay,
            onTap: () => _launch(_whatsappUri),
          ),
          _ContactTile(
            icon: Icons.mail_rounded,
            label: 'Email',
            value: _emailDisplay,
            onTap: () => _launch(_emailUri),
          ),
        ],
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppTheme.spaceMD),
      child: ListTile(
        leading: Icon(icon, color: AppTheme.primary),
        title: Text(label, style: AppText.subtitle),
        subtitle: Text(value),
        trailing: const Icon(Icons.open_in_new_rounded, size: 18),
        onTap: onTap,
      ),
    );
  }
}
