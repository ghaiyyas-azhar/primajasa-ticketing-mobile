import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/app_storage.dart';
import '../../../core/theme.dart';
import '../../../services/auth_controller.dart';
import '../onboarding/onboarding_screen.dart';

/// Startup screen: restores the persisted session (token + `/me` check)
/// then lets the router redirect to `/` or `/login`.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    );
    _controller.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final onboardingDone = await OnboardingScreen.isDone();
      final token = await AppStorage.readToken();
      if (!mounted) return;
      // First launch without a session → show onboarding before login.
      if (!onboardingDone && (token == null || token.isEmpty)) {
        context.go('/onboarding');
      }
      if (!mounted) return;
      await context.read<AuthController>().init();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: AppTheme.primary,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppTheme.primary,
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppTheme.primary,
                AppTheme.primaryDark,
              ],
            ),
          ),
          child: SafeArea(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  // Logo mark on white surface (asset is red-on-transparent)
                  Container(
                    width: 104,
                    height: 104,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    padding: const EdgeInsets.all(AppTheme.spaceLG),
                    child: Image.asset('assets/images/primajasa_mark.png'),
                  ),
                  const SizedBox(height: AppTheme.spaceSM),
                  Text(
                    'PO Bus Primajasa',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const Spacer(flex: 2),
                  // Loading indicator
                  const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  ),
                  const SizedBox(height: AppTheme.spaceXXXL),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
