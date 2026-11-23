import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/theme.dart';
import '../../../services/auth_controller.dart';

/// Customer Settings screen: account, security, notifications,
/// support, about, logout.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(AppTheme.spaceMD),
        children: [
          _Section(
            title: 'Akun',
            children: [
              _MenuTile(
                icon: Icons.person_outline,
                title: 'Ubah Profil',
                onTap: () => context.pushNamed(Routes.editProfile),
              ),
              _MenuTile(
                icon: Icons.lock_outline,
                title: 'Ganti Kata Sandi',
                onTap: () => context.pushNamed(Routes.changePassword),
              ),
            ],
          ),
          _Section(
            title: 'Notifikasi',
            children: [
              _MenuTile(
                icon: Icons.notifications,
                title: 'Preferensi Notifikasi',
                onTap: () => context.pushNamed(Routes.notificationPreferences),
              ),
            ],
          ),
          _Section(
            title: 'Bantuan',
            children: [
              _MenuTile(
                icon: Icons.help_outline,
                title: 'FAQ / Bantuan',
                onTap: () => context.pushNamed(Routes.faq),
              ),
              _MenuTile(
                icon: Icons.support_agent,
                title: 'Hubungi Dukungan',
                onTap: () => _showSupportInfo(context),
              ),
            ],
          ),
          _Section(
            title: 'Tentang Aplikasi',
            children: [
              _MenuTile(
                icon: Icons.info_outline,
                title: 'Tentang / Versi',
                onTap: () => _showAbout(context),
              ),
              _MenuTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Kebijakan Privasi',
                onTap: () => context.pushNamed(Routes.privacy),
              ),
              _MenuTile(
                icon: Icons.description_outlined,
                title: 'Syarat & Ketentuan',
                onTap: () => context.pushNamed(Routes.terms),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.spaceMD),
          _MenuTile(
            icon: Icons.logout_rounded,
            title: 'Keluar',
            danger: true,
            onTap: () => _logout(context),
            showDivider: false,
          ),
        ],
      ),
    );
  }

  void _showSupportInfo(BuildContext context) {
    context.pushNamed(Routes.contact);
  }

  void _showAbout(BuildContext context) {
    context.pushNamed(Routes.about);
  }

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar?'),
        content: const Text('Anda akan keluar dari aplikasi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await context.read<AuthController>().logout();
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
        Padding(
          padding: const EdgeInsets.only(top: AppTheme.spaceMD, bottom: AppTheme.spaceSM),
          child: Text(title, style: AppText.headline),
        ),
        ...children,
        const SizedBox(height: AppTheme.spaceMD),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.danger = false,
    this.showDivider = true,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool danger;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListTile(
          leading: Icon(icon, color: danger ? AppTheme.error : AppTheme.primary),
          title: Text(
            title,
            style: AppText.subtitle.copyWith(
              color: danger ? AppTheme.error : null,
              fontWeight: FontWeight.w600,
            ),
          ),
          trailing: const Icon(Icons.chevron_right_rounded, color: AppTheme.textSecondary),
          onTap: onTap,
        ),
        if (showDivider) const Divider(height: 1),
      ],
    );
  }
}
