import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app.dart';
import '../../../core/config.dart';
import '../../../core/theme.dart';
import '../../../data/models/user.dart';
import '../../../services/auth_controller.dart';

/// Profile tab: account info + menu (edit profile, change password,
/// booking history, my tickets, logout).
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar?'),
        content: const Text('Anda akan keluar dari aplikasi.'),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusLG),
        ),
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

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: user == null
          ? const Center(
              child: Text('Tidak ada data pengguna.', style: AppText.subtitle),
            )
          : ListView(
              padding: const EdgeInsets.all(AppTheme.spaceLG),
              children: [
                _ProfileHeader(user: user),
                const SizedBox(height: AppTheme.spaceLG),
                _MenuTile(
                  icon: Icons.edit_outlined,
                  title: 'Ubah Profil',
                  onTap: () => context.pushNamed(Routes.editProfile),
                ),
                _MenuTile(
                  icon: Icons.lock_outline_rounded,
                  title: 'Ganti Kata Sandi',
                  onTap: () => context.pushNamed(Routes.changePassword),
                ),
                _MenuTile(
                  icon: Icons.history_rounded,
                  title: 'Riwayat Booking',
                  onTap: () => context.pushNamed(Routes.history),
                ),
                _MenuTile(
                  icon: Icons.confirmation_number_outlined,
                  title: 'Tiket Saya',
                  onTap: () => context.pushNamed(Routes.tickets),
                ),
                _MenuTile(
                  icon: Icons.stars_rounded,
                  title: 'Poin Loyalitas',
                  onTap: () => context.pushNamed(Routes.loyalty),
                ),
                _MenuTile(
                  icon: Icons.help_outline_rounded,
                  title: 'FAQ / Bantuan',
                  onTap: () => context.pushNamed(Routes.faq),
                ),
                _MenuTile(
                  icon: Icons.notifications_outlined,
                  title: 'Notifikasi',
                  onTap: () => context.pushNamed(Routes.notifications),
                ),
                _MenuTile(
                  icon: Icons.settings_outlined,
                  title: 'Pengaturan',
                  onTap: () => context.pushNamed(Routes.settings),
                ),
                const SizedBox(height: AppTheme.spaceSM),
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusLG),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: _MenuTile(
                    icon: Icons.logout_rounded,
                    title: 'Keluar',
                    danger: true,
                    onTap: () => _logout(context),
                    showDivider: false,
                  ),
                ),
              ],
            ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spaceXL),
        child: Row(
          children: [
            _Avatar(user: user),
            const SizedBox(width: AppTheme.spaceLG),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    style: AppText.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppTheme.spaceXXS),
                  Text(
                    user.email,
                    style: AppText.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppTheme.spaceXXS),
                  Text(
                    user.phone,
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
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    final avatarPath = user.avatar;
    final hasAvatar = avatarPath != null && avatarPath.isNotEmpty;
    return CircleAvatar(
      radius: 32,
      backgroundColor: AppTheme.primaryLight,
      backgroundImage: hasAvatar
          ? NetworkImage(AppConfig.storageUrl(avatarPath))
          : null,
      child: hasAvatar
          ? null
          : Text(
              user.name.isEmpty ? '?' : user.name[0].toUpperCase(),
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppTheme.primary,
              ),
            ),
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
    final color = danger ? AppTheme.secondary : AppTheme.textPrimary;
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spaceLG,
          ),
          leading: Icon(
            icon,
            color: danger ? AppTheme.secondary : AppTheme.primary,
            size: 22,
          ),
          title: Text(
            title,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w500,
              fontSize: 15,
            ),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: danger ? AppTheme.secondary.withValues(alpha: 0.5) : AppTheme.textSecondary,
            size: 22,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusLG),
          ),
          onTap: onTap,
        ),
        if (showDivider)
          const Divider(
            height: 1,
            indent: AppTheme.spaceLG,
            endIndent: AppTheme.spaceLG,
          ),
      ],
    );
  }
}
