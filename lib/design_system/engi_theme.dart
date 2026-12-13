import 'package:flutter/material.dart';

import 'design_tokens.dart';

/// Central Material 3 theme. New screens should consume Theme.of(context),
/// not hardcoded widget colors, so visual changes remain low-cost.
abstract final class EngiTheme {
  static ThemeData get light => forLocale(Brightness.light, const Locale('en'));
  static ThemeData get dark => forLocale(Brightness.dark, const Locale('en'));

  static ThemeData forLocale(Brightness brightness, Locale locale) {
    final isDark = brightness == Brightness.dark;
    final arabic = locale.languageCode == 'ar';
    final font = arabic ? 'IBMPlexSansArabic' : 'Manrope';
    final fallback = arabic ? 'Manrope' : 'IBMPlexSansArabic';
    final surface = isDark ? EngiColors.darkSurface : const Color(0xFFF5E8CF);
    final background = isDark ? EngiColors.darkCanvas : const Color(0xFFEBDAB5);
    final border = isDark ? EngiColors.darkBorder : const Color(0xFFBDA585);

    final scheme = ColorScheme.fromSeed(
      seedColor: isDark ? EngiColors.caramel : const Color(0xFF5A2414),
      brightness: brightness,
    ).copyWith(
      primary: isDark ? EngiColors.darkInk : const Color(0xFF5A2414),
      onPrimary: isDark ? EngiColors.darkCanvas : const Color(0xFFEBDAB5),
      primaryContainer: isDark ? EngiColors.darkAction : const Color(0xFF26A8A1),
      onPrimaryContainer: isDark ? EngiColors.accentInk : const Color(0xFF102D2B),
      secondary: isDark ? EngiColors.darkSuccess : const Color(0xFF146B67),
      onSecondary: isDark ? EngiColors.darkCanvas : Colors.white,
      secondaryContainer: isDark ? const Color(0xFF17483D) : const Color(0xFF26A8A1),
      onSecondaryContainer: isDark ? EngiColors.darkSuccess : const Color(0xFF102D2B),
      tertiary: isDark ? const Color(0xFFB3C7D5) : const Color(0xFF5A2414),
      onTertiary: isDark ? EngiColors.darkCanvas : Colors.white,
      surface: surface,
      surfaceContainerLowest: background,
      surfaceContainerLow: isDark ? EngiColors.darkRaised : surface,
      surfaceContainer: surface,
      surfaceContainerHigh: isDark ? EngiColors.darkRaised : const Color(0xFFD0E5D7),
      surfaceContainerHighest: isDark ? EngiColors.darkBorder : const Color(0xFFEBDAB5),
      onSurface: isDark ? EngiColors.darkInk : const Color(0xFF332219),
      onSurfaceVariant: isDark ? EngiColors.darkMuted : const Color(0xFF6C5141),
      outline: isDark ? const Color(0xFF758595) : const Color(0xFF8C6E55),
      outlineVariant: border,
      surfaceTint: Colors.transparent,
      error: isDark ? const Color(0xFFFFA28C) : const Color(0xFFAD392B),
      onError: isDark ? EngiColors.darkCanvas : Colors.white,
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
        fillColor: isDark ? EngiColors.darkRaised : surface,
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
          foregroundColor: isDark ? EngiColors.darkAction : const Color(0xFF146B67),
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
        indicatorColor: isDark ? EngiColors.darkSelection : const Color(0xFFD0E5D7),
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
        backgroundColor: isDark ? EngiColors.darkRaised : scheme.primary,
        contentTextStyle: TextStyle(color: isDark ? EngiColors.darkInk : background),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EngiRadius.md),
        ),
        elevation: 4,
        showCloseIcon: true,
        closeIconColor: isDark ? EngiColors.darkInk : background,
      ),
    );
  }
}
