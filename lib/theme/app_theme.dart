import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Visual themes selectable on the Theme tab and persisted across restarts.
enum HelmindThemeMode {
  light,
  dark,
  ai,
}

extension HelmindThemeModeX on HelmindThemeMode {
  String get storageKey {
    switch (this) {
      case HelmindThemeMode.light:
        return 'light';
      case HelmindThemeMode.dark:
        return 'dark';
      case HelmindThemeMode.ai:
        return 'ai';
    }
  }

  String get title {
    switch (this) {
      case HelmindThemeMode.light:
        return 'Light Theme';
      case HelmindThemeMode.dark:
        return 'Dark Theme';
      case HelmindThemeMode.ai:
        return 'AI Theme';
    }
  }

  String get subtitle {
    switch (this) {
      case HelmindThemeMode.light:
        return 'Clean, bright, soft-tinted health dashboard';
      case HelmindThemeMode.dark:
        return 'Modern dark interface with balanced contrast';
      case HelmindThemeMode.ai:
        return 'Futuristic gradients, glowing accents & neural styling';
    }
  }

  static HelmindThemeMode fromKey(String? value) {
    switch (value) {
      case 'dark':
        return HelmindThemeMode.dark;
      case 'ai':
        return HelmindThemeMode.ai;
      case 'light':
      default:
        return HelmindThemeMode.light;
    }
  }
}

/// Theme-aware design tokens injected via [ThemeData.extensions].
class HelmindPalette extends ThemeExtension<HelmindPalette> {
  final HelmindThemeMode mode;
  final Color background;
  final Color backgroundAccent;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceWell;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color primaryAccent;
  final Color secondaryAccent;
  final Color glowColor;
  final Color navBarBg;
  final Color navSelectedBg;
  final Color shadowColor;
  final Color green;
  final Color yellow;
  final Color red;
  final List<Color> heroGradient;

  const HelmindPalette({
    required this.mode,
    required this.background,
    required this.backgroundAccent,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceWell,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.primaryAccent,
    required this.secondaryAccent,
    required this.glowColor,
    required this.navBarBg,
    required this.navSelectedBg,
    required this.shadowColor,
    required this.green,
    required this.yellow,
    required this.red,
    required this.heroGradient,
  });

  bool get isLight => mode == HelmindThemeMode.light;
  bool get isDark => mode == HelmindThemeMode.dark;
  bool get isAi => mode == HelmindThemeMode.ai;

  static HelmindPalette of(BuildContext context) {
    return Theme.of(context).extension<HelmindPalette>() ?? light;
  }

  /// Light Theme — crisp neutral off-white canvas & pure white quiet cards
  /// inspired directly by the reference UI.
  static const HelmindPalette light = HelmindPalette(
    mode: HelmindThemeMode.light,
    background: Color(0xFFF5F6FA),
    backgroundAccent: Color(0xFFECEFF6),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFFAFBFD),
    surfaceWell: Color(0xFFF6F7FB),
    border: Color(0xFFE6EAF0),
    borderStrong: Color(0xFFD2D8E2),
    textPrimary: Color(0xFF151922),
    textSecondary: Color(0xFF646D7E),
    textMuted: Color(0xFF939CAD),
    primaryAccent: Color(0xFF3B82F6),
    secondaryAccent: Color(0xFF10B981),
    glowColor: Color(0xFF3B82F6),
    navBarBg: Color(0xFFFFFFFF),
    navSelectedBg: Color(0xFFF1F5FD),
    shadowColor: Color(0x0A0F172A),
    green: Color(0xFF16A34A),
    yellow: Color(0xFFD97706),
    red: Color(0xFFDC2626),
    heroGradient: <Color>[
      Color(0xFFFFFFFF),
      Color(0xFFFAFBFD),
    ],
  );

  /// Dark Theme — sophisticated neutral charcoal surfaces with crisp hierarchy.
  static const HelmindPalette dark = HelmindPalette(
    mode: HelmindThemeMode.dark,
    background: Color(0xFF0C0F14),
    backgroundAccent: Color(0xFF11161E),
    surface: Color(0xFF141922),
    surfaceElevated: Color(0xFF1A202B),
    surfaceWell: Color(0xFF0F131A),
    border: Color(0x16FFFFFF),
    borderStrong: Color(0x28FFFFFF),
    textPrimary: Color(0xFFF4F6FA),
    textSecondary: Color(0xFF9CA6B8),
    textMuted: Color(0xFF677285),
    primaryAccent: Color(0xFF38BDF8),
    secondaryAccent: Color(0xFF22C55E),
    glowColor: Color(0xFF38BDF8),
    navBarBg: Color(0xFF11151D),
    navSelectedBg: Color(0x1438BDF8),
    shadowColor: Color(0x38000000),
    green: Color(0xFF22C55E),
    yellow: Color(0xFFF59E0B),
    red: Color(0xFFEF4444),
    heroGradient: <Color>[
      Color(0xFF161C26),
      Color(0xFF121720),
    ],
  );

  /// AI Theme — refined dark-indigo industrial tech surfaces with restrained cyan accents.
  static const HelmindPalette ai = HelmindPalette(
    mode: HelmindThemeMode.ai,
    background: Color(0xFF070A14),
    backgroundAccent: Color(0xFF0C1224),
    surface: Color(0xFF0E1424),
    surfaceElevated: Color(0xFF131B30),
    surfaceWell: Color(0xFF0A0F1D),
    border: Color(0x2438BDF8),
    borderStrong: Color(0x4738BDF8),
    textPrimary: Color(0xFFF1F5FF),
    textSecondary: Color(0xFF96A7C8),
    textMuted: Color(0xFF617196),
    primaryAccent: Color(0xFF38BDF8),
    secondaryAccent: Color(0xFF818CF8),
    glowColor: Color(0xFF38BDF8),
    navBarBg: Color(0xFF0A0F1D),
    navSelectedBg: Color(0x1A38BDF8),
    shadowColor: Color(0x1F38BDF8),
    green: Color(0xFF2CEAA3),
    yellow: Color(0xFFF59E0B),
    red: Color(0xFFF43F5E),
    heroGradient: <Color>[
      Color(0xFF111930),
      Color(0xFF0C1222),
    ],
  );

  /// Builds a quiet, refined card decoration with neutral surface and hairline
  /// border (never filling the entire card with bright accent colors).
  BoxDecoration cardDecoration({
    Color? pastelTint,
    Color? borderColor,
    double radius = 20,
    bool emphasizeGlow = false,
  }) {
    if (isLight) {
      return BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? border,
          width: 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: shadowColor,
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      );
    }

    if (isAi) {
      final Color edgeAccent = borderColor ??
          (emphasizeGlow ? borderStrong : border);
      return BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            surfaceElevated,
            surface,
          ],
        ),
        border: Border.all(
          color: edgeAccent,
          width: 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: emphasizeGlow
                ? glowColor.withValues(alpha: 0.12)
                : const Color(0x28000000),
            blurRadius: emphasizeGlow ? 18 : 12,
            offset: const Offset(0, 6),
          ),
        ],
      );
    }

    // Dark theme — quiet neutral charcoal surface
    return BoxDecoration(
      color: surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? border,
        width: 1,
      ),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: shadowColor,
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }

  Color riskColor(String label) {
    switch (label.toLowerCase()) {
      case 'green':
        return green;
      case 'red':
        return red;
      case 'yellow':
        return yellow;
      default:
        return primaryAccent;
    }
  }

  @override
  HelmindPalette copyWith({
    HelmindThemeMode? mode,
    Color? background,
    Color? backgroundAccent,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceWell,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? primaryAccent,
    Color? secondaryAccent,
    Color? glowColor,
    Color? navBarBg,
    Color? navSelectedBg,
    Color? shadowColor,
    Color? green,
    Color? yellow,
    Color? red,
    List<Color>? heroGradient,
  }) {
    return HelmindPalette(
      mode: mode ?? this.mode,
      background: background ?? this.background,
      backgroundAccent: backgroundAccent ?? this.backgroundAccent,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceWell: surfaceWell ?? this.surfaceWell,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      primaryAccent: primaryAccent ?? this.primaryAccent,
      secondaryAccent: secondaryAccent ?? this.secondaryAccent,
      glowColor: glowColor ?? this.glowColor,
      navBarBg: navBarBg ?? this.navBarBg,
      navSelectedBg: navSelectedBg ?? this.navSelectedBg,
      shadowColor: shadowColor ?? this.shadowColor,
      green: green ?? this.green,
      yellow: yellow ?? this.yellow,
      red: red ?? this.red,
      heroGradient: heroGradient ?? this.heroGradient,
    );
  }

  @override
  HelmindPalette lerp(ThemeExtension<HelmindPalette>? other, double t) {
    if (other is! HelmindPalette) return this;
    return HelmindPalette(
      mode: t < 0.5 ? mode : other.mode,
      background: Color.lerp(background, other.background, t)!,
      backgroundAccent:
          Color.lerp(backgroundAccent, other.backgroundAccent, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceWell: Color.lerp(surfaceWell, other.surfaceWell, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      primaryAccent: Color.lerp(primaryAccent, other.primaryAccent, t)!,
      secondaryAccent: Color.lerp(secondaryAccent, other.secondaryAccent, t)!,
      glowColor: Color.lerp(glowColor, other.glowColor, t)!,
      navBarBg: Color.lerp(navBarBg, other.navBarBg, t)!,
      navSelectedBg: Color.lerp(navSelectedBg, other.navSelectedBg, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
      green: Color.lerp(green, other.green, t)!,
      yellow: Color.lerp(yellow, other.yellow, t)!,
      red: Color.lerp(red, other.red, t)!,
      heroGradient: <Color>[
        Color.lerp(heroGradient[0], other.heroGradient[0], t)!,
        Color.lerp(heroGradient[1], other.heroGradient[1], t)!,
      ],
    );
  }
}

/// Builds the full Material 3 [ThemeData] for the chosen [HelmindThemeMode].
ThemeData buildHelmindTheme(HelmindThemeMode mode) {
  final HelmindPalette palette = switch (mode) {
    HelmindThemeMode.light => HelmindPalette.light,
    HelmindThemeMode.dark => HelmindPalette.dark,
    HelmindThemeMode.ai => HelmindPalette.ai,
  };

  final Brightness brightness =
      palette.isLight ? Brightness.light : Brightness.dark;

  final ColorScheme colorScheme = ColorScheme(
    brightness: brightness,
    primary: palette.primaryAccent,
    onPrimary: palette.isLight ? Colors.white : const Color(0xFF04101B),
    secondary: palette.secondaryAccent,
    onSecondary: palette.isLight ? Colors.white : const Color(0xFF050B16),
    error: palette.red,
    onError: Colors.white,
    surface: palette.surface,
    onSurface: palette.textPrimary,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: palette.background,
    fontFamily: 'Roboto',
    extensions: <ThemeExtension<dynamic>>[palette],
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: palette.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            palette.isLight ? Brightness.dark : Brightness.light,
        statusBarBrightness: brightness,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: palette.border,
      thickness: 1,
      space: 1,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: palette.surfaceElevated,
      contentTextStyle: TextStyle(
        color: palette.textPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: palette.borderStrong),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: palette.primaryAccent,
    ),
  );
}

/// Legacy color tokens preserved for existing widgets/tests.
class AppColors {
  AppColors._();

  static const Color background = Color(0xFF07090E);
  static const Color backgroundSecondary = Color(0xFF0B0F17);
  static const Color surface = Color(0xFF101620);
  static const Color surfaceElevated = Color(0xFF161E2B);
  static const Color surfaceWell = Color(0xFF090D14);

  static const Color borderSubtle = Color(0x14FFFFFF);
  static const Color borderMedium = Color(0x22FFFFFF);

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

/// Reusable card gradients and borders preserved for legacy widgets.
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

/// Preserved legacy helper returning the dark Smart Helmet theme.
ThemeData buildSmartHelmetTheme() {
  return buildHelmindTheme(HelmindThemeMode.dark);
}
