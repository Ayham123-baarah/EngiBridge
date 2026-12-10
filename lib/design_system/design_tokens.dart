import 'package:flutter/material.dart';

/// Shared visual tokens for EngiBridge.
///
/// Keep new screens consistent by using these values instead of inventing
/// different colors, corners, and spacing on each page.
abstract final class EngiColors {
  // Approved brand palette.
  static const canvas = Color(0xFFEBDAB5);
  static const primary = Color(0xFF5A2414);
  static const accent = Color(0xFF26A8A1);

  // Supporting colors for readable text and distinct surfaces.
  static const surface = Color(0xFFF5E8CF);
  // Keep the UI 2.0 surface roles while using the original palette.
  static const background = canvas;
  static const softSurface = surface;
  static const ink = Color(0xFF332219);
  static const muted = Color(0xFF6C5141);
  static const border = Color(0xFFBDA585);
  static const strongBorder = Color(0xFF8C6E55);
  static const accentInk = Color(0xFF102D2B);
  static const accentDark = Color(0xFF146B67);
  static const darkCanvas = Color(0xFF211A16);
  static const darkSurface = Color(0xFF30251E);
  static const darkBorder = Color(0xFF79604C);
  static const darkMuted = Color(0xFFD1BEA5);

  // Compatibility alias until older screen styling is migrated.
  static const navy = primary;
}

abstract final class EngiSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

abstract final class EngiRadius {
  static const double sm = 9;
  static const double md = 12;
  static const double lg = 16;
}

abstract final class EngiBreakpoints {
  static const double desktop = 900;
}

/// Shared content alignment for the desktop header and Home screen.
abstract final class EngiContent {
  static const double maxWidth = 1180;
  static const double desktopInset = 24;
  static const double mobileInset = 16;

  static double insetFor(double width) =>
      width < 600 ? mobileInset : desktopInset;
}

/// Shared desktop sidebar measurements for the main and admin workspaces.
abstract final class EngiSidebar {
  static const double width = 220;
  static const EdgeInsets padding = EdgeInsets.fromLTRB(14, 22, 14, 8);
}
