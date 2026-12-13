import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/design_tokens.dart';
import 'package:engibridge/design_system/engi_theme.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

void main() {
  test('light theme uses approved warm palette', () {
    final theme = EngiTheme.light;
    expect(theme.scaffoldBackgroundColor, const Color(0xFFF9F6F2));
    expect(theme.colorScheme.surface, const Color(0xFFFFFFFF));
    expect(theme.colorScheme.outlineVariant, const Color(0xFFE8DCCF));
    expect(theme.colorScheme.primary, const Color(0xFF172A37));
    expect(theme.colorScheme.primaryContainer, const Color(0xFFB87333));
    expect(theme.navigationBarTheme.backgroundColor, EngiColors.surface);
  });
  test('Arabic and English use bundled identity fonts', () {
    expect(EngiTheme.light.textTheme.bodyMedium?.fontFamily, 'Manrope');
    expect(EngiTheme.forLocale(Brightness.dark, const Locale('ar')).textTheme.bodyMedium?.fontFamily, 'IBMPlexSansArabic');
  });
  test('dark theme headings and card actions have readable contrast', () {
    final theme = EngiTheme.dark;
    final scheme = theme.colorScheme;
    expect(theme.scaffoldBackgroundColor, EngiColors.darkCanvas);
    expect(scheme.surface, EngiColors.darkSurface);
    expect(contrast(scheme.primary, theme.scaffoldBackgroundColor), greaterThanOrEqualTo(4.5));
    expect(contrast(scheme.primary, scheme.surface), greaterThanOrEqualTo(4.5));
    expect(contrast(scheme.secondary, scheme.surface), greaterThanOrEqualTo(4.5));
    expect(contrast(scheme.secondary, theme.scaffoldBackgroundColor), greaterThanOrEqualTo(4.5));
  });

  for (final theme in [EngiTheme.light, EngiTheme.dark]) {
    test('readable foreground colors in ${theme.brightness.name} mode', () {
      final scheme = theme.colorScheme;
      expect(contrast(scheme.primary, scheme.onPrimary), greaterThanOrEqualTo(4.5));
      expect(contrast(scheme.surface, scheme.onSurface), greaterThanOrEqualTo(4.5));
      expect(contrast(scheme.surface, scheme.onSurfaceVariant), greaterThanOrEqualTo(4.5));
      expect(contrast(scheme.primaryContainer, scheme.onPrimaryContainer), greaterThanOrEqualTo(4.5));
    });
  }
}
