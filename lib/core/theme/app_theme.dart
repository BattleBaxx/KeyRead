import 'package:material_ui/material_ui.dart';

/// Exact color tokens extracted from `docs/design/` (light-mode-first,
/// high-contrast cobalt/coral/emerald palette).
abstract final class AppColors {
  // Primary Cobalt
  static const Color cobaltElectric = Color(0xFF1D4ED8);
  static const Color cobaltLip = Color(0xFF002682);
  static const Color lightPrimary = Color(0xFF0037B0);
  static const Color lightOnPrimary = Color(0xFFFFFFFF);
  static const Color lightPrimaryContainer = Color(0xFFDCE1FF);
  static const Color lightOnPrimaryContainer = Color(0xFF001551);

  // Secondary Coral (Tricky)
  static const Color coralBright = Color(0xFFF66018);
  static const Color coralLip = Color(0xFFA73A00);
  static const Color coralTint = Color(0xFFFFEDE7);
  static const Color lightSecondary = Color(0xFFA73A00);
  static const Color lightOnSecondary = Color(0xFFFFFFFF);
  static const Color lightSecondaryContainer = Color(0xFFFFEDE7);
  static const Color lightOnSecondaryContainer = Color(0xFF5A1C00);

  // Tertiary Emerald (Active / Playing)
  static const Color emeraldActive = Color(0xFF007A53);
  static const Color emeraldLip = Color(0xFF004F35);
  static const Color emeraldTint = Color(0xFFBEFFDC);
  static const Color lightTertiary = Color(0xFF004F35);
  static const Color lightOnTertiary = Color(0xFFFFFFFF);
  static const Color lightTertiaryContainer = Color(0xFFBEFFDC);
  static const Color lightOnTertiaryContainer = Color(0xFF002114);

  // Surfaces, Neutral Keycaps & Ink
  static const Color keycapLip = Color(0xFFC4C5D7);
  static const Color silentInk = Color(0xFF8E90A0);
  static const Color lightError = Color(0xFFBA1A1A);
  static const Color lightOnError = Color(0xFFFFFFFF);
  static const Color lightBackground = Color(0xFFF9F9FF);
  static const Color lightOnBackground = Color(0xFF141B2B);
  static const Color lightSurface = Color(0xFFF9F9FF);
  static const Color lightSurfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color lightSurfaceContainerLow = Color(0xFFF1F3FF);
  static const Color lightSurfaceContainer = Color(0xFFE9EDFF);
  static const Color lightSurfaceContainerHigh = Color(0xFFE1E8FD);
  static const Color lightOnSurface = Color(0xFF141B2B);
  static const Color lightOnSurfaceVariant = Color(0xFF434655);
  static const Color lightOutline = Color(0xFF747686);
  static const Color lightOutlineVariant = Color(0xFFC4C5D7);
}

/// Spacing & border-radius tokens extracted from `docs/design/`.
abstract final class AppSpacing {
  static const double gutterXs = 4.0;
  static const double gutterSm = 8.0;
  static const double gutterMd = 12.0;
  static const double gutterLg = 16.0;
  static const double gutterXl = 20.0;
  static const double section = 24.0;
  static const double pageMargin = 20.0;

  // Border Radii
  static const double radiusSm = 12.0;
  static const double radiusDefault = 16.0;
  static const double radiusMd = 20.0;
  static const double radiusLg = 24.0;
  static const double radiusXl = 28.0;
  static const double radiusFull = 9999.0;

  // Transitions
  static const Duration keycapPressDuration = Duration(milliseconds: 90);
  static const Duration syllableHighlightDuration = Duration(milliseconds: 140);
  static const Duration surfaceEnterDuration = Duration(milliseconds: 200);
  static const Curve keycapPressCurve = Cubic(0.2, 0.0, 0.0, 1.0);
}

/// Typography hierarchy extracted from `docs/design/`.
abstract final class AppTypography {
  static const TextStyle displayLg = TextStyle(
    fontSize: 44,
    height: 50 / 44,
    letterSpacing: -0.75,
    fontWeight: FontWeight.w800,
    color: AppColors.lightOnSurface,
  );

  static const TextStyle displayLgMobile = TextStyle(
    fontSize: 32,
    height: 38 / 32,
    letterSpacing: -0.5,
    fontWeight: FontWeight.w800,
    color: AppColors.lightOnSurface,
  );

  static const TextStyle headlineLg = TextStyle(
    fontSize: 34,
    height: 40 / 34,
    letterSpacing: -0.25,
    fontWeight: FontWeight.w700,
    color: AppColors.lightOnSurface,
  );

  static const TextStyle headlineLgMobile = TextStyle(
    fontSize: 26,
    height: 32 / 26,
    letterSpacing: -0.25,
    fontWeight: FontWeight.w700,
    color: AppColors.lightOnSurface,
  );

  static const TextStyle headlineSm = TextStyle(
    fontSize: 22,
    height: 28 / 22,
    letterSpacing: 0,
    fontWeight: FontWeight.w700,
    color: AppColors.lightOnSurface,
  );

  static const TextStyle titleLg = TextStyle(
    fontSize: 20,
    height: 26 / 20,
    letterSpacing: 0,
    fontWeight: FontWeight.w600,
    color: AppColors.lightOnSurface,
  );

  static const TextStyle titleMd = TextStyle(
    fontSize: 16,
    height: 22 / 16,
    letterSpacing: 0,
    fontWeight: FontWeight.w600,
    color: AppColors.lightOnSurface,
  );

  static const TextStyle bodyLg = TextStyle(
    fontSize: 17,
    height: 25 / 17,
    letterSpacing: 0,
    fontWeight: FontWeight.w400,
    color: AppColors.lightOnSurface,
  );

  static const TextStyle bodyMd = TextStyle(
    fontSize: 15,
    height: 22 / 15,
    letterSpacing: 0,
    fontWeight: FontWeight.w400,
    color: AppColors.lightOnSurface,
  );

  static const TextStyle labelLg = TextStyle(
    fontSize: 15,
    height: 20 / 15,
    letterSpacing: 0.1,
    fontWeight: FontWeight.w600,
    color: AppColors.lightOnSurface,
  );

  static const TextStyle labelSm = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    letterSpacing: 0.2,
    fontWeight: FontWeight.w600,
    color: AppColors.lightOnSurfaceVariant,
  );

  static const TextStyle monoMd = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    letterSpacing: 0,
    fontWeight: FontWeight.w500,
    color: AppColors.lightOnSurface,
  );
}

/// 3D keycap box-shadow and offset helpers matching `docs/design/`.
abstract final class KeycapStyle {
  static List<BoxShadow> lipShadow({
    required Color lipColor,
    required double height,
  }) {
    return [
      BoxShadow(
        color: lipColor,
        offset: Offset(0, height),
        blurRadius: 0,
      ),
    ];
  }

  /// Cobalt keycap (`0 5px 0 #002682`, pressed `translateY(4px)`, `0 1px 0`).
  static BoxDecoration cobalt({
    bool isPressed = false,
    double borderRadius = AppSpacing.radiusFull,
  }) {
    return BoxDecoration(
      color: AppColors.cobaltElectric,
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(color: AppColors.cobaltLip, width: 2),
      boxShadow: lipShadow(
        lipColor: AppColors.cobaltLip,
        height: isPressed ? 1.0 : 5.0,
      ),
    );
  }

  /// Emerald active keycap (`0 5px 0 #004F35`, pressed `translateY(4px)`, `0 1px 0`).
  static BoxDecoration emerald({
    bool isPressed = false,
    double borderRadius = AppSpacing.radiusFull,
  }) {
    return BoxDecoration(
      color: AppColors.emeraldActive,
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(color: AppColors.emeraldLip, width: 2),
      boxShadow: lipShadow(
        lipColor: AppColors.emeraldLip,
        height: isPressed ? 1.0 : 5.0,
      ),
    );
  }

  /// Coral keycap (`0 4px 0 #A73A00`, pressed `translateY(3px)`, `0 1px 0`).
  static BoxDecoration coral({
    bool isPressed = false,
    double borderRadius = AppSpacing.radiusFull,
  }) {
    return BoxDecoration(
      color: AppColors.lightSecondary,
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(color: AppColors.coralLip, width: 2),
      boxShadow: lipShadow(
        lipColor: AppColors.coralLip,
        height: isPressed ? 1.0 : 4.0,
      ),
    );
  }

  /// Neutral keycap (`0 4px 0 #C4C5D7`, pressed `translateY(3px)`, `0 1px 0`).
  static BoxDecoration neutral({
    bool isPressed = false,
    Color backgroundColor = AppColors.lightSurfaceContainerLowest,
    Color borderColor = AppColors.lightOutlineVariant,
    Color lipColor = AppColors.keycapLip,
    double borderRadius = AppSpacing.radiusFull,
  }) {
    return BoxDecoration(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(color: borderColor, width: 2),
      boxShadow: lipShadow(
        lipColor: lipColor,
        height: isPressed ? 1.0 : 4.0,
      ),
    );
  }
}

/// Light-mode-first, high-contrast Material theme for KeyRead.
abstract final class AppTheme {
  static ThemeData get light {
    const colorScheme = ColorScheme.light(
      primary: AppColors.cobaltElectric,
      onPrimary: AppColors.lightOnPrimary,
      primaryContainer: AppColors.lightPrimaryContainer,
      onPrimaryContainer: AppColors.lightOnPrimaryContainer,
      secondary: AppColors.lightSecondary,
      onSecondary: AppColors.lightOnSecondary,
      secondaryContainer: AppColors.lightSecondaryContainer,
      onSecondaryContainer: AppColors.lightOnSecondaryContainer,
      tertiary: AppColors.emeraldActive,
      onTertiary: AppColors.lightOnTertiary,
      tertiaryContainer: AppColors.lightTertiaryContainer,
      onTertiaryContainer: AppColors.lightOnTertiaryContainer,
      error: AppColors.lightError,
      onError: AppColors.lightOnError,
      surface: AppColors.lightSurface,
      onSurface: AppColors.lightOnSurface,
      onSurfaceVariant: AppColors.lightOnSurfaceVariant,
      outline: AppColors.lightOutline,
      outlineVariant: AppColors.lightOutlineVariant,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.lightSurface,
      textTheme: const TextTheme(
        displayLarge: AppTypography.displayLg,
        displayMedium: AppTypography.displayLgMobile,
        headlineLarge: AppTypography.headlineLg,
        headlineMedium: AppTypography.headlineLgMobile,
        headlineSmall: AppTypography.headlineSm,
        titleLarge: AppTypography.titleLg,
        titleMedium: AppTypography.titleMd,
        bodyLarge: AppTypography.bodyLg,
        bodyMedium: AppTypography.bodyMd,
        labelLarge: AppTypography.labelLg,
        labelSmall: AppTypography.labelSm,
      ),
    );
  }
}
