import 'package:flutter/material.dart';

/// Shared visual tokens for EngiBridge.
///
/// Keep new screens consistent by using these values instead of inventing
/// different colors, corners, and spacing on each page.
abstract final class EngiColors {
  static const primary = Color(0xFF2457E6);
  static const accent = Color(0xFF16B5A8);
  static const navy = Color(0xFF0D1B3A);
  static const canvas = Color(0xFFF6F8FC);
  static const ink = Color(0xFF15233B);
  static const muted = Color(0xFF66758C);
  static const border = Color(0xFFE3E9F2);
  static const darkCanvas = Color(0xFF0B1221);
  static const darkSurface = Color(0xFF162239);
  static const darkBorder = Color(0xFF30415D);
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
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 24;
}

abstract final class EngiBreakpoints {
  static const double desktop = 900;
}
