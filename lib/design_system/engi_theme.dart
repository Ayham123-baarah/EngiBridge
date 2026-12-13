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
      seedColor: EngiColors.caramel,
      brightness: brightness,
    ).copyWith(
      primary: isDark ? EngiColors.darkAction : EngiColors.actionText,
      onPrimary: isDark ? EngiColors.accentInk : Colors.white,
      primaryContainer: isDark ? EngiColors.darkAction : EngiColors.caramel,
      onPrimaryContainer: EngiColors.accentInk,
      secondary: isDark ? EngiColors.darkSuccess : EngiColors.success,
      onSecondary: isDark ? EngiColors.darkCanvas : Colors.white,
      secondaryContainer: isDark ? const Color(0xFF17483D) : const Color(0xFFD7EEE5),
      onSecondaryContainer: isDark ? EngiColors.darkSuccess : EngiColors.success,
      tertiary: isDark ? const Color(0xFFB3C7D5) : const Color(0xFF455B6B),
      onTertiary: isDark ? EngiColors.darkCanvas : Colors.white,
      surface: surface,
      surfaceContainerLowest: background,
      surfaceContainerLow: isDark ? EngiColors.darkRaised : EngiColors.softSurface,
      surfaceContainer: surface,
      surfaceContainerHigh: isDark ? EngiColors.darkRaised : EngiColors.lightSelection,
      surfaceContainerHighest: isDark ? EngiColors.darkBorder : const Color(0xFFE7D0B7),
      onSurface: isDark ? EngiColors.darkInk : EngiColors.ink,
      onSurfaceVariant: isDark ? EngiColors.darkMuted : EngiColors.muted,
      outline: isDark ? const Color(0xFF758595) : EngiColors.strongBorder,
      outlineVariant: border,
      surfaceTint: Colors.transparent,
      error: isDark ? const Color(0xFFFFA28C) : const Color(0xFFAD392B),
      onError: isDark ? EngiColors.darkCanvas : Colors.white,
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
        fontFamilyFallback: const ['Inter', 'Tajawal', 'Arial'],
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
          backgroundColor: scheme.primaryContainer,
          foregroundColor: scheme.onPrimaryContainer,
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
        backgroundColor: surface,
        indicatorColor: isDark ? EngiColors.darkSelection : EngiColors.lightSelection,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? scheme.primary : scheme.onSurfaceVariant,
        )),
        labelTextStyle: WidgetStateProperty.all(
          TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w500),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? EngiColors.darkRaised : EngiColors.primary,
        contentTextStyle: TextStyle(color: isDark ? EngiColors.darkInk : EngiColors.canvas),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EngiRadius.md),
        ),
        elevation: 4,
        showCloseIcon: true,
        closeIconColor: isDark ? EngiColors.darkInk : EngiColors.canvas,
      ),
    );
  }
}
