import 'package:flutter/material.dart';

import 'design_tokens.dart';

/// Central Material 3 theme. New screens should consume Theme.of(context),
/// not hardcoded widget colors, so visual changes remain low-cost.
abstract final class EngiTheme {
  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => forLocale(Brightness.dark, const Locale('en'));

  static ThemeData forLocale(Brightness brightness, Locale locale) =>
      brightness == Brightness.dark
          ? _PremiumDarkTheme.forLocale(brightness, locale)
          : light;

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

// Preserve the premium dark theme independently of the original light palette.
abstract final class _PremiumDarkTheme {

  static ThemeData forLocale(Brightness brightness, Locale locale) {
    final isDark = brightness == Brightness.dark;
    final arabic = locale.languageCode == 'ar';
    final font = arabic ? 'IBMPlexSansArabic' : 'Manrope';
    final fallback = arabic ? 'Manrope' : 'IBMPlexSansArabic';
    final surface = isDark ? const Color(0xFF1A2029) : const Color(0xFFFFFFFF);
    final background = isDark ? const Color(0xFF101419) : const Color(0xFFF9F6F2);
    final border = isDark ? const Color(0xFF35424E) : const Color(0xFFE8DCCF);

    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFFB87333),
      brightness: brightness,
    ).copyWith(
      primary: isDark ? const Color(0xFFF4F1EA) : const Color(0xFF172A37),
      onPrimary: isDark ? const Color(0xFF101419) : Colors.white,
      primaryContainer: isDark ? const Color(0xFFC98B50) : const Color(0xFFB87333),
      onPrimaryContainer: const Color(0xFF24170F),
      secondary: isDark ? const Color(0xFF39C6A0) : const Color(0xFF087F65),
      onSecondary: isDark ? const Color(0xFF101419) : Colors.white,
      secondaryContainer: isDark ? const Color(0xFF17483D) : const Color(0xFFD7EEE5),
      onSecondaryContainer: isDark ? const Color(0xFF39C6A0) : const Color(0xFF087F65),
      tertiary: isDark ? const Color(0xFFB3C7D5) : const Color(0xFF455B6B),
      onTertiary: isDark ? const Color(0xFF101419) : Colors.white,
      surface: surface,
      surfaceContainerLowest: background,
      surfaceContainerLow: isDark ? const Color(0xFF27313C) : const Color(0xFFF3EEE8),
      surfaceContainer: surface,
      surfaceContainerHigh: isDark ? const Color(0xFF27313C) : const Color(0xFFF3E3D3),
      surfaceContainerHighest: isDark ? const Color(0xFF35424E) : const Color(0xFFEDE5DC),
      onSurface: isDark ? const Color(0xFFF4F1EA) : const Color(0xFF172A37),
      onSurfaceVariant: isDark ? const Color(0xFFB8C2CC) : const Color(0xFF625F60),
      outline: isDark ? const Color(0xFF758595) : const Color(0xFF9D8C7C),
      outlineVariant: border,
      surfaceTint: Colors.transparent,
      error: isDark ? const Color(0xFFFFA28C) : const Color(0xFFAD392B),
      onError: isDark ? const Color(0xFF101419) : Colors.white,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      fontFamily: font,
      visualDensity: VisualDensity.adaptivePlatformDensity,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
        fontFamilyFallback: [fallback, 'Arial'],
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
        elevation: isDark ? 0 : 1,
        shadowColor: Colors.black.withValues(alpha: .07),
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EngiRadius.md),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF27313C) : surface,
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
          borderSide: BorderSide(color: scheme.secondary, width: 1.8),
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
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: isDark ? const Color(0xFFC98B50) : const Color(0xFF85491F),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.sm)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 12 : 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.lg),
          side: BorderSide(color: border)),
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
        indicatorColor: isDark ? const Color(0xFF493525) : const Color(0xFFF3E3D3),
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
        backgroundColor: isDark ? const Color(0xFF27313C) : const Color(0xFF172A37),
        contentTextStyle: TextStyle(color: isDark ? const Color(0xFFF4F1EA) : const Color(0xFFF9F6F2)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EngiRadius.md),
        ),
        elevation: 4,
        showCloseIcon: true,
        closeIconColor: isDark ? const Color(0xFFF4F1EA) : const Color(0xFFF9F6F2),
      ),
    );
  }
}
