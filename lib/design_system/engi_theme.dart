import 'package:flutter/material.dart';

import 'design_tokens.dart';

/// Central Material 3 theme. New screens should consume Theme.of(context),
/// not hardcoded widget colors, so visual changes remain low-cost.
abstract final class EngiTheme {
  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final surface = isDark ? EngiColors.darkSurface : Colors.white;
    final background = isDark ? EngiColors.darkCanvas : EngiColors.canvas;
    final border = isDark ? EngiColors.darkBorder : EngiColors.border;

    final scheme = ColorScheme.fromSeed(
      seedColor: EngiColors.primary,
      brightness: brightness,
    ).copyWith(
      primary: isDark ? const Color(0xFF91AEFF) : EngiColors.primary,
      onPrimary: isDark ? EngiColors.navy : Colors.white,
      secondary: isDark ? const Color(0xFF72E0D5) : EngiColors.accent,
      surface: surface,
      onSurface: isDark ? const Color(0xFFE8EDF8) : EngiColors.ink,
      outline: border,
      outlineVariant: border,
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
        elevation: 0,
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
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(EngiRadius.sm),
          borderSide: BorderSide(color: scheme.primary, width: 1.8),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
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
      dividerTheme: DividerThemeData(color: border, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF30415D) : EngiColors.navy,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EngiRadius.sm),
        ),
      ),
    );
  }
}
