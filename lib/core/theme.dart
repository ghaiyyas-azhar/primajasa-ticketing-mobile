import 'package:flutter/material.dart';

/// Primajasa brand theme (Material 3, red/dark-red identity).
class AppTheme {
  AppTheme._();

  // ── Brand Colors ──────────────────────────────────────────────

  /// Primajasa brand red (primary UI color).
  static const Color primary = Color(0xFFA71920);

  static const Color primaryDark = Color(0xFF8F141B);

  static const Color primaryLight = Color(0xFFF9E8E9);

  /// Primajasa secondary / dark red (accent, emphasis).
  static const Color secondary = Color(0xFF820000);

  /// Warm accent (gold/amber) for vouchers and highlights.
  static const Color accent = Color(0xFFFFB300);

  static const Color background = Color(0xFFF5F6F7);

  static const Color surface = Colors.white;

  static const Color border = Color(0xFFE2E4E7);

  static const Color textPrimary = Color(0xFF202124);

  static const Color textSecondary = Color(0xFF6B7280);

  static const Color error = Color(0xFFDC2626);

  // ── Spacing Scale ─────────────────────────────────────────────

  static const double spaceXXS = 2;
  static const double spaceXS = 4;
  static const double spaceSM = 8;
  static const double spaceMD = 12;
  static const double spaceLG = 16;
  static const double spaceXL = 20;
  static const double spaceXXL = 24;
  static const double spaceXXXL = 32;
  static const double spaceHuge = 40;
  static const double spaceGiant = 48;

  // ── Border Radius ─────────────────────────────────────────────

  static const double radiusSM = 8;
  static const double radiusMD = 12;
  static const double radiusLG = 16;
  static const double radiusXL = 20;
  static const double radiusXXL = 28;
  static const double radiusFull = 999;

  // ── ThemeData ─────────────────────────────────────────────────

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      secondary: secondary,
      surface: surface,
      error: error,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'PlusJakartaSans',
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(fontFamily: 'PlusJakartaSans', 
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: primary.withValues(alpha: 0.5),
          disabledForegroundColor: Colors.white70,
          minimumSize: const Size(120, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMD),
          ),
          textStyle: const TextStyle(fontFamily: 'PlusJakartaSans', 
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          minimumSize: const Size(88, 52),
          side: const BorderSide(color: primary, width: 1.4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMD),
          ),
          textStyle: const TextStyle(fontFamily: 'PlusJakartaSans', 
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: const TextStyle(fontFamily: 'PlusJakartaSans', 
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMD),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMD),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMD),
          borderSide: const BorderSide(color: primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMD),
          borderSide: const BorderSide(color: error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMD),
          borderSide: const BorderSide(color: error, width: 1.6),
        ),
        labelStyle: const TextStyle(fontFamily: 'PlusJakartaSans', 
          color: textSecondary,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelStyle: const TextStyle(fontFamily: 'PlusJakartaSans', 
          color: primary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: const TextStyle(fontFamily: 'PlusJakartaSans', 
          color: textSecondary,
          fontSize: 14,
        ),
        prefixIconColor: textSecondary,
        errorStyle: const TextStyle(fontFamily: 'PlusJakartaSans', 
          color: error,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMD),
        ),
        contentTextStyle: const TextStyle(fontFamily: 'PlusJakartaSans', 
          color: Colors.white,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFEEF0F3),
        thickness: 1,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLG),
          side: const BorderSide(color: border),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: Colors.transparent,
      ),
    );
  }
}

/// Shared text styles for consistent typography across screens.
abstract class AppText {
  static const TextStyle display = TextStyle(fontFamily: 'PlusJakartaSans', 
    fontSize: 28,
    fontWeight: FontWeight.w800,
    color: AppTheme.textPrimary,
    letterSpacing: 1.5,
  );

  static const TextStyle headline = TextStyle(fontFamily: 'PlusJakartaSans', 
    fontSize: 24,
    fontWeight: FontWeight.w800,
    color: AppTheme.textPrimary,
  );

  static const TextStyle titleLarge = TextStyle(fontFamily: 'PlusJakartaSans', 
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppTheme.textPrimary,
  );

  static const TextStyle title = TextStyle(fontFamily: 'PlusJakartaSans', 
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: AppTheme.textPrimary,
  );

  static const TextStyle subtitle = TextStyle(fontFamily: 'PlusJakartaSans', 
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppTheme.textSecondary,
  );

  static const TextStyle body = TextStyle(fontFamily: 'PlusJakartaSans', 
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppTheme.textPrimary,
  );

  static const TextStyle bodyMedium = TextStyle(fontFamily: 'PlusJakartaSans', 
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppTheme.textPrimary,
  );

  static const TextStyle bodySmall = TextStyle(fontFamily: 'PlusJakartaSans', 
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppTheme.textSecondary,
  );

  static const TextStyle caption = TextStyle(fontFamily: 'PlusJakartaSans', 
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppTheme.textSecondary,
  );

  static const TextStyle label = TextStyle(fontFamily: 'PlusJakartaSans', 
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppTheme.textSecondary,
    letterSpacing: 0.3,
  );

  static const TextStyle buttonText = TextStyle(fontFamily: 'PlusJakartaSans', 
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );
}

/// Reusable spacing widgets.
class Spacing {
  Spacing._();

  static const Widget heightXS = SizedBox(height: AppTheme.spaceXS);
  static const Widget heightSM = SizedBox(height: AppTheme.spaceSM);
  static const Widget heightMD = SizedBox(height: AppTheme.spaceMD);
  static const Widget heightLG = SizedBox(height: AppTheme.spaceLG);
  static const Widget heightXL = SizedBox(height: AppTheme.spaceXL);
  static const Widget heightXXL = SizedBox(height: AppTheme.spaceXXL);
  static const Widget heightXXXL = SizedBox(height: AppTheme.spaceXXXL);

  static const Widget widthXS = SizedBox(width: AppTheme.spaceXS);
  static const Widget widthSM = SizedBox(width: AppTheme.spaceSM);
  static const Widget widthMD = SizedBox(width: AppTheme.spaceMD);
  static const Widget widthLG = SizedBox(width: AppTheme.spaceLG);
}
