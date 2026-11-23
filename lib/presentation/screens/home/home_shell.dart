import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';

/// Root scaffold hosting the four bottom-tab branches
/// (Home, Tickets, History, Profile) via `StatefulShellRoute`.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          border: Border(
            top: BorderSide(color: AppTheme.border, width: 0.5),
          ),
        ),
        child: SafeArea(
          child: NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            height: 64,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            indicatorColor: AppTheme.primary.withValues(alpha: 0.1),
            onDestinationSelected: (index) => navigationShell.goBranch(
              index,
              initialLocation: index == navigationShell.currentIndex,
            ),
            destinations: const [
              NavigationDestination(
                icon: Icon(
                  Icons.home_outlined,
                  size: 24,
                ),
                selectedIcon: Icon(
                  Icons.home_rounded,
                  size: 24,
                  color: AppTheme.primary,
                ),
                label: 'Beranda',
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.confirmation_number_outlined,
                  size: 24,
                ),
                selectedIcon: Icon(
                  Icons.confirmation_number_rounded,
                  size: 24,
                  color: AppTheme.primary,
                ),
                label: 'Tiket',
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.receipt_long_outlined,
                  size: 24,
                ),
                selectedIcon: Icon(
                  Icons.receipt_long_rounded,
                  size: 24,
                  color: AppTheme.primary,
                ),
                label: 'Riwayat',
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.notifications_outlined,
                  size: 24,
                ),
                selectedIcon: Icon(
                  Icons.notifications_rounded,
                  size: 24,
                  color: AppTheme.primary,
                ),
                label: 'Notifikasi',
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.person_outline_rounded,
                  size: 24,
                ),
                selectedIcon: Icon(
                  Icons.person_rounded,
                  size: 24,
                  color: AppTheme.primary,
                ),
                label: 'Profil',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
