import 'package:flutter/material.dart';

/// Shared visual tokens for EngiBridge.
///
/// Keep new screens consistent by using these values instead of inventing
/// different colors, corners, and spacing on each page.
abstract final class EngiColors {
  // Warm Premium Engineering: shared brand and semantic colors.
  static const canvas = Color(0xFFF9F6F1);
  static const primary = Color(0xFF5A3A2E);
  static const accent = Color(0xFFC2854D);
  static const caramel = accent;
  static const actionText = Color(0xFF85491F);
  static const success = Color(0xFF08745A);
  static const darkSuccess = Color(0xFF42D5AE);
  static const surface = Color(0xFFFFF9F2);
  static const background = canvas;
  static const softSurface = Color(0xFFF2E6D7);
  static const ink = Color(0xFF2B211C);
  static const muted = Color(0xFF625F60);
  static const border = Color(0xFFE7DCCD);
  static const strongBorder = Color(0xFF9B8371);
  static const accentInk = Color(0xFF24170F);
  static const accentDark = Color(0xFF85491F);
  static const darkCanvas = Color(0xFF0E1117);
  static const darkSurface = Color(0xFF1A2028);
  static const darkRaised = Color(0xFF27313C);
  static const darkBorder = Color(0xFF3B4A57);
  static const darkMuted = Color(0xFFB8C2CC);
  static const darkInk = Color(0xFFF5E9DA);
  static const darkAction = Color(0xFFE4B17F);
  static const darkSelection = Color(0xFF503A2B);
  static const lightSelection = Color(0xFFF2E1CE);

  // Compatibility alias for older brand styling.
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
