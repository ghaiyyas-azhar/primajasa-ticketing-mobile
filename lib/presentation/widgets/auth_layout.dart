import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';

/// Branded layout for the Login/Register screens: red header with the
/// Primajasa logo + wordmark, then a scrollable white form card.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;

  final String subtitle;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).viewPadding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: AppTheme.primaryDark,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppTheme.primary,
        body: Column(
          children: [
            // ── Red branded header ────────────────────────────────
            Container(
              width: double.infinity,
              padding: EdgeInsets.only(
                top: topPadding + MediaQuery.of(context).viewPadding.top * 0.3,
                bottom: AppTheme.spaceXXXL,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppTheme.primary, AppTheme.primaryDark],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.spaceLG,
                      vertical: AppTheme.spaceSM,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                    ),
                    child: Image.asset(
                      'assets/images/primajasa_logo.png',
                      height: 44,
                    ),
                  ),
                  SizedBox(height: AppTheme.spaceSM),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),

            // ── White form card ───────────────────────────────────
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(AppTheme.radiusXXL),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppTheme.radiusXXL),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppTheme.spaceXXL,
                      AppTheme.spaceXXXL,
                      AppTheme.spaceXXL,
                      AppTheme.spaceXXL,
                    ),
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(title, style: AppText.headline),
                        const SizedBox(height: AppTheme.spaceXS),
                        Text(
                          'Masukkan kredensial Anda untuk melanjutkan',
                          style: AppText.bodySmall,
                        ),
                        const SizedBox(height: AppTheme.spaceXXL),
                        child,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
