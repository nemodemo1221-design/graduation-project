import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Color tokens for the Smart Helmet dark telemetry design system.
class AppColors {
  AppColors._();

  static const Color background = Color(0xFF07090E);
  static const Color backgroundSecondary = Color(0xFF0B0F17);
  static const Color surface = Color(0xFF101620);
  static const Color surfaceElevated = Color(0xFF161E2B);
  static const Color surfaceWell = Color(0xFF090D14);

  static const Color borderSubtle = Color(0x14FFFFFF);
  static const Color borderMedium = Color(0x22FFFFFF);

  // Core signature accents inspired by the reference design.
  static const Color mint = Color(0xFF2CEAA3);
  static const Color mintBright = Color(0xFF42F5B3);
  static const Color mintDark = Color(0xFF0F2D25);

  static const Color cyan = Color(0xFF38BDF8);
  static const Color blue = Color(0xFF3B82F6);
  static const Color amber = Color(0xFFF5B731);
  static const Color orange = Color(0xFFFF8A3D);
  static const Color violet = Color(0xFFA78BFA);
  static const Color crimson = Color(0xFFFB5A6E);
  static const Color slate = Color(0xFF64748B);

  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);
}

/// Consistent typography helpers with tabular numerals for live telemetry.
class AppTextStyles {
  AppTextStyles._();

  static const List<FontFeature> tabular = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static const TextStyle screenTitle = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    color: AppColors.textPrimary,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: AppColors.textPrimary,
  );

  static const TextStyle cardTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    color: AppColors.textPrimary,
  );

  static const TextStyle subtitle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  static const TextStyle metricHero = TextStyle(
    fontSize: 42,
    fontWeight: FontWeight.w700,
    letterSpacing: -1.2,
    height: 1.0,
    color: AppColors.textPrimary,
    fontFeatures: tabular,
  );

  static const TextStyle metricLarge = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    height: 1.1,
    color: AppColors.textPrimary,
    fontFeatures: tabular,
  );

  static const TextStyle metricMedium = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: AppColors.textPrimary,
    fontFeatures: tabular,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
  );

  static const TextStyle micro = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
  );

  static const TextStyle badge = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
  );
}

/// Reusable card gradients and borders.
class AppDecorations {
  AppDecorations._();

  static BoxDecoration card({
    Color? borderColor,
    double radius = 20,
    List<Color>? gradientColors,
  }) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradientColors ??
            const <Color>[
              Color(0xFF141B26),
              Color(0xFF0E131B),
            ],
      ),
      border: Border.all(
        color: borderColor ?? AppColors.borderSubtle,
        width: 1,
      ),
      boxShadow: const <BoxShadow>[
        BoxShadow(
          color: Color(0x40000000),
          blurRadius: 20,
          offset: Offset(0, 10),
        ),
      ],
    );
  }

  static BoxDecoration innerWell({
    Color? borderColor,
    double radius = 14,
  }) {
    return BoxDecoration(
      color: AppColors.surfaceWell,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? AppColors.borderSubtle,
        width: 1,
      ),
    );
  }
}

/// Builds the global Material 3 dark theme for SmartHelmetApp.
ThemeData buildSmartHelmetTheme() {
  const ColorScheme colorScheme = ColorScheme.dark(
    primary: AppColors.mint,
    onPrimary: Color(0xFF05140F),
    secondary: AppColors.cyan,
    onSecondary: Color(0xFF05131A),
    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,
    error: AppColors.crimson,
    onError: Colors.white,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.background,
    fontFamily: 'Roboto',
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.borderSubtle,
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surfaceElevated,
      contentTextStyle: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.borderMedium),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.mint,
    ),
  );
}
