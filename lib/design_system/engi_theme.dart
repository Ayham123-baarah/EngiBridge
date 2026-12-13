import 'package:flutter/material.dart';

import 'design_tokens.dart';

/// Central Material 3 theme. New screens should consume Theme.of(context),
/// not hardcoded widget colors, so visual changes remain low-cost.
abstract final class EngiTheme {
  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final surface = isDark ? EngiColors.darkSurface : EngiColors.surface;
    final background = isDark ? EngiColors.darkCanvas : EngiColors.background;
    final border = isDark ? EngiColors.darkBorder : EngiColors.border;

    final scheme = ColorScheme.fromSeed(
      seedColor: EngiColors.primary,
      brightness: brightness,
    ).copyWith(
      primary: isDark ? EngiColors.canvas : EngiColors.primary,
      onPrimary: isDark ? EngiColors.primary : EngiColors.canvas,
      primaryContainer: EngiColors.accent,
      onPrimaryContainer: EngiColors.accentInk,
      secondary: isDark ? EngiColors.accent : EngiColors.accentDark,
      onSecondary: isDark ? EngiColors.accentInk : EngiColors.surface,
      secondaryContainer: EngiColors.accent,
      onSecondaryContainer: EngiColors.accentInk,
      tertiary: isDark ? EngiColors.canvas : EngiColors.primary,
      onTertiary: isDark ? EngiColors.primary : EngiColors.canvas,
      surface: surface,
      surfaceContainerLowest: background,
      surfaceContainerLow: isDark ? const Color(0xFF382D25) : EngiColors.softSurface,
      surfaceContainer: surface,
      surfaceContainerHigh: isDark ? const Color(0xFF403329) : surface,
      surfaceContainerHighest: isDark ? const Color(0xFF4C3D32) : surface,
      onSurface: isDark ? EngiColors.canvas : EngiColors.ink,
      onSurfaceVariant: isDark ? EngiColors.darkMuted : EngiColors.muted,
      outline: isDark ? EngiColors.darkMuted : EngiColors.strongBorder,
      outlineVariant: border,
      surfaceTint: Colors.transparent,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 1,
        shadowColor: Colors.black.withValues(alpha: .09),
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EngiRadius.md),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: EngiSpace.md,
          vertical: EngiSpace.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(EngiRadius.sm),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(EngiRadius.sm),
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(EngiRadius.sm),
          borderSide: BorderSide(color: scheme.primary, width: 1.8),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(
            horizontal: EngiSpace.lg,
            vertical: EngiSpace.md,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EngiRadius.sm),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EngiRadius.sm),
          ),
          side: BorderSide(color: border),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: EngiColors.primary,
        indicatorColor: EngiColors.accent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? EngiColors.accentInk : EngiColors.canvas,
        )),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(color: EngiColors.canvas, fontWeight: FontWeight.w500),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: EngiColors.primary,
        contentTextStyle: const TextStyle(color: EngiColors.canvas),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EngiRadius.md),
        ),
        elevation: 4,
        showCloseIcon: true,
        closeIconColor: EngiColors.canvas,
      ),
    );
  }
}
