import 'package:flutter/material.dart';

/// Shared visual tokens for EngiBridge.
///
/// Keep new screens consistent by using these values instead of inventing
/// different colors, corners, and spacing on each page.
abstract final class EngiColors {
  // Warm Premium Engineering: shared brand and semantic colors.
  static const canvas = Color(0xFFF9F6F2);
  static const primary = Color(0xFF172A37);
  static const accent = Color(0xFFB87333);
  static const caramel = accent;
  static const actionText = Color(0xFF85491F);
  static const success = Color(0xFF087F65);
  static const darkSuccess = Color(0xFF39C6A0);
  static const surface = Color(0xFFFFFFFF);
  static const background = canvas;
  static const softSurface = Color(0xFFF3EEE8);
  static const ink = Color(0xFF172A37);
  static const muted = Color(0xFF625F60);
  static const border = Color(0xFFE8DCCF);
  static const strongBorder = Color(0xFF9D8C7C);
  static const accentInk = Color(0xFF24170F);
  static const accentDark = Color(0xFF85491F);
  static const darkCanvas = Color(0xFF101419);
  static const darkSurface = Color(0xFF1A2029);
  static const darkRaised = Color(0xFF27313C);
  static const darkBorder = Color(0xFF35424E);
  static const darkMuted = Color(0xFFB8C2CC);
  static const darkInk = Color(0xFFF4F1EA);
  static const darkAction = Color(0xFFC98B50);
  static const darkSelection = Color(0xFF493525);
  static const lightSelection = Color(0xFFF3E3D3);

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
