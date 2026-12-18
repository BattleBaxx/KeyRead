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

/// Semantic color palette supporting both light and dark themes via [ThemeExtension].
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.surface,
    required this.surfaceContainerLowest,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outline,
    required this.outlineVariant,
    required this.keycapLip,
    required this.silentInk,
    required this.error,
    required this.cobalt,
    required this.cobaltLip,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.onPrimary,
    required this.coral,
    required this.coralLip,
    required this.coralTint,
    required this.secondary,
    required this.onSecondary,
    required this.onSecondaryContainer,
    required this.emerald,
    required this.emeraldLip,
    required this.emeraldTint,
    required this.onTertiary,
  });

  final Color surface;
  final Color surfaceContainerLowest;
  final Color surfaceContainerLow;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color outline;
  final Color outlineVariant;
  final Color keycapLip;
  final Color silentInk;
  final Color error;
  final Color cobalt;
  final Color cobaltLip;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color onPrimary;
  final Color coral;
  final Color coralLip;
  final Color coralTint;
  final Color secondary;
  final Color onSecondary;
  final Color onSecondaryContainer;
  final Color emerald;
  final Color emeraldLip;
  final Color emeraldTint;
  final Color onTertiary;

  static const AppPalette light = AppPalette(
    surface: AppColors.lightSurface,
    surfaceContainerLowest: AppColors.lightSurfaceContainerLowest,
    surfaceContainerLow: AppColors.lightSurfaceContainerLow,
    surfaceContainer: AppColors.lightSurfaceContainer,
    surfaceContainerHigh: AppColors.lightSurfaceContainerHigh,
    onSurface: AppColors.lightOnSurface,
    onSurfaceVariant: AppColors.lightOnSurfaceVariant,
    outline: AppColors.lightOutline,
    outlineVariant: AppColors.lightOutlineVariant,
    keycapLip: AppColors.keycapLip,
    silentInk: AppColors.silentInk,
    error: AppColors.lightError,
    cobalt: AppColors.cobaltElectric,
    cobaltLip: AppColors.cobaltLip,
    primaryContainer: AppColors.lightPrimaryContainer,
    onPrimaryContainer: AppColors.lightOnPrimaryContainer,
    onPrimary: AppColors.lightOnPrimary,
    coral: AppColors.coralBright,
    coralLip: AppColors.coralLip,
    coralTint: AppColors.coralTint,
    secondary: AppColors.lightSecondary,
    onSecondary: AppColors.lightOnSecondary,
    onSecondaryContainer: AppColors.lightOnSecondaryContainer,
    emerald: AppColors.emeraldActive,
    emeraldLip: AppColors.emeraldLip,
    emeraldTint: AppColors.emeraldTint,
    onTertiary: AppColors.lightOnTertiary,
  );

  static const AppPalette dark = AppPalette(
    surface: Color(0xFF0E1320),
    surfaceContainerLowest: Color(0xFF171E31),
    surfaceContainerLow: Color(0xFF1C243A),
    surfaceContainer: Color(0xFF232D47),
    surfaceContainerHigh: Color(0xFF2C3857),
    onSurface: Color(0xFFF1F4FF),
    onSurfaceVariant: Color(0xFFB3BCD4),
    outline: Color(0xFF6B7694),
    outlineVariant: Color(0xFF394566),
    keycapLip: Color(0xFF090D16),
    silentInk: Color(0xFF7D87A3),
    error: Color(0xFFFF6B6B),
    cobalt: Color(0xFF3B6FF5),
    cobaltLip: Color(0xFF173BA3),
    primaryContainer: Color(0xFF1C2E66),
    onPrimaryContainer: Color(0xFFDCE4FF),
    onPrimary: Color(0xFFFFFFFF),
    coral: Color(0xFFFF7A38),
    coralLip: Color(0xFF9C3A0B),
    coralTint: Color(0xFF3B1E12),
    secondary: Color(0xFFFF945E),
    onSecondary: Color(0xFF141B2B),
    onSecondaryContainer: Color(0xFFFFD8C7),
    emerald: Color(0xFF16A374),
    emeraldLip: Color(0xFF065239),
    emeraldTint: Color(0xFF103829),
    onTertiary: Color(0xFFFFFFFF),
  );

  @override
  AppPalette copyWith({
    Color? surface,
    Color? surfaceContainerLowest,
    Color? surfaceContainerLow,
    Color? surfaceContainer,
    Color? surfaceContainerHigh,
    Color? onSurface,
    Color? onSurfaceVariant,
    Color? outline,
    Color? outlineVariant,
    Color? keycapLip,
    Color? silentInk,
    Color? error,
    Color? cobalt,
    Color? cobaltLip,
    Color? primaryContainer,
    Color? onPrimaryContainer,
    Color? onPrimary,
    Color? coral,
    Color? coralLip,
    Color? coralTint,
    Color? secondary,
    Color? onSecondary,
    Color? onSecondaryContainer,
    Color? emerald,
    Color? emeraldLip,
    Color? emeraldTint,
    Color? onTertiary,
  }) {
    return AppPalette(
      surface: surface ?? this.surface,
      surfaceContainerLowest:
          surfaceContainerLowest ?? this.surfaceContainerLowest,
      surfaceContainerLow: surfaceContainerLow ?? this.surfaceContainerLow,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh ?? this.surfaceContainerHigh,
      onSurface: onSurface ?? this.onSurface,
      onSurfaceVariant: onSurfaceVariant ?? this.onSurfaceVariant,
      outline: outline ?? this.outline,
      outlineVariant: outlineVariant ?? this.outlineVariant,
      keycapLip: keycapLip ?? this.keycapLip,
      silentInk: silentInk ?? this.silentInk,
      error: error ?? this.error,
      cobalt: cobalt ?? this.cobalt,
      cobaltLip: cobaltLip ?? this.cobaltLip,
      primaryContainer: primaryContainer ?? this.primaryContainer,
      onPrimaryContainer: onPrimaryContainer ?? this.onPrimaryContainer,
      onPrimary: onPrimary ?? this.onPrimary,
      coral: coral ?? this.coral,
      coralLip: coralLip ?? this.coralLip,
      coralTint: coralTint ?? this.coralTint,
      secondary: secondary ?? this.secondary,
      onSecondary: onSecondary ?? this.onSecondary,
      onSecondaryContainer: onSecondaryContainer ?? this.onSecondaryContainer,
      emerald: emerald ?? this.emerald,
      emeraldLip: emeraldLip ?? this.emeraldLip,
      emeraldTint: emeraldTint ?? this.emeraldTint,
      onTertiary: onTertiary ?? this.onTertiary,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceContainerLowest:
          Color.lerp(surfaceContainerLowest, other.surfaceContainerLowest, t)!,
      surfaceContainerLow:
          Color.lerp(surfaceContainerLow, other.surfaceContainerLow, t)!,
      surfaceContainer: Color.lerp(surfaceContainer, other.surfaceContainer, t)!,
      surfaceContainerHigh:
          Color.lerp(surfaceContainerHigh, other.surfaceContainerHigh, t)!,
      onSurface: Color.lerp(onSurface, other.onSurface, t)!,
      onSurfaceVariant: Color.lerp(onSurfaceVariant, other.onSurfaceVariant, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
      outlineVariant: Color.lerp(outlineVariant, other.outlineVariant, t)!,
      keycapLip: Color.lerp(keycapLip, other.keycapLip, t)!,
      silentInk: Color.lerp(silentInk, other.silentInk, t)!,
      error: Color.lerp(error, other.error, t)!,
      cobalt: Color.lerp(cobalt, other.cobalt, t)!,
      cobaltLip: Color.lerp(cobaltLip, other.cobaltLip, t)!,
      primaryContainer: Color.lerp(primaryContainer, other.primaryContainer, t)!,
      onPrimaryContainer:
          Color.lerp(onPrimaryContainer, other.onPrimaryContainer, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      coral: Color.lerp(coral, other.coral, t)!,
      coralLip: Color.lerp(coralLip, other.coralLip, t)!,
      coralTint: Color.lerp(coralTint, other.coralTint, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      onSecondary: Color.lerp(onSecondary, other.onSecondary, t)!,
      onSecondaryContainer:
          Color.lerp(onSecondaryContainer, other.onSecondaryContainer, t)!,
      emerald: Color.lerp(emerald, other.emerald, t)!,
      emeraldLip: Color.lerp(emeraldLip, other.emeraldLip, t)!,
      emeraldTint: Color.lerp(emeraldTint, other.emeraldTint, t)!,
      onTertiary: Color.lerp(onTertiary, other.onTertiary, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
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
    Color backgroundColor = AppColors.cobaltElectric,
    Color borderColor = AppColors.cobaltLip,
    Color lipColor = AppColors.cobaltLip,
    double borderRadius = AppSpacing.radiusFull,
  }) {
    return BoxDecoration(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(color: borderColor, width: 2),
      boxShadow: lipShadow(
        lipColor: lipColor,
        height: isPressed ? 1.0 : 5.0,
      ),
    );
  }

  /// Emerald active keycap (`0 5px 0 #004F35`, pressed `translateY(4px)`, `0 1px 0`).
  static BoxDecoration emerald({
    bool isPressed = false,
    Color backgroundColor = AppColors.emeraldActive,
    Color borderColor = AppColors.emeraldLip,
    Color lipColor = AppColors.emeraldLip,
    double borderRadius = AppSpacing.radiusFull,
  }) {
    return BoxDecoration(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(color: borderColor, width: 2),
      boxShadow: lipShadow(
        lipColor: lipColor,
        height: isPressed ? 1.0 : 5.0,
      ),
    );
  }

  /// Coral keycap (`0 4px 0 #A73A00`, pressed `translateY(3px)`, `0 1px 0`).
  static BoxDecoration coral({
    bool isPressed = false,
    Color backgroundColor = AppColors.lightSecondary,
    Color borderColor = AppColors.coralLip,
    Color lipColor = AppColors.coralLip,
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

/// High-contrast Material light and dark themes for KeyRead.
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
      extensions: const [AppPalette.light],
    );
  }

  static ThemeData get dark {
    const palette = AppPalette.dark;
    final colorScheme = ColorScheme.dark(
      primary: palette.cobalt,
      onPrimary: palette.onPrimary,
      primaryContainer: palette.primaryContainer,
      onPrimaryContainer: palette.onPrimaryContainer,
      secondary: palette.secondary,
      onSecondary: palette.onSecondary,
      secondaryContainer: palette.coralTint,
      onSecondaryContainer: palette.onSecondaryContainer,
      tertiary: palette.emerald,
      onTertiary: palette.onTertiary,
      tertiaryContainer: palette.emeraldTint,
      onTertiaryContainer: palette.onSurface,
      error: palette.error,
      onError: const Color(0xFF1A0707),
      surface: palette.surface,
      onSurface: palette.onSurface,
      onSurfaceVariant: palette.onSurfaceVariant,
      outline: palette.outline,
      outlineVariant: palette.outlineVariant,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.surface,
      textTheme: TextTheme(
        displayLarge: AppTypography.displayLg.copyWith(color: palette.onSurface),
        displayMedium:
            AppTypography.displayLgMobile.copyWith(color: palette.onSurface),
        headlineLarge:
            AppTypography.headlineLg.copyWith(color: palette.onSurface),
        headlineMedium:
            AppTypography.headlineLgMobile.copyWith(color: palette.onSurface),
        headlineSmall:
            AppTypography.headlineSm.copyWith(color: palette.onSurface),
        titleLarge: AppTypography.titleLg.copyWith(color: palette.onSurface),
        titleMedium: AppTypography.titleMd.copyWith(color: palette.onSurface),
        bodyLarge: AppTypography.bodyLg.copyWith(color: palette.onSurface),
        bodyMedium: AppTypography.bodyMd.copyWith(color: palette.onSurface),
        labelLarge: AppTypography.labelLg.copyWith(color: palette.onSurface),
        labelSmall:
            AppTypography.labelSm.copyWith(color: palette.onSurfaceVariant),
      ),
      extensions: const [AppPalette.dark],
    );
  }
}
