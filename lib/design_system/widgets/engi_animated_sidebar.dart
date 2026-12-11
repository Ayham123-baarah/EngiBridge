import 'package:flutter/material.dart';

import '../design_tokens.dart';

/// Change the navigation and workspace widths in a single layout pass.
/// Animating width would re-layout every retained page on every frame.
class EngiAnimatedSidebar extends StatelessWidget {
  const EngiAnimatedSidebar({super.key, required this.collapsed,
    required this.child});
  final bool collapsed;
  final Widget child;

  static const double compactWidth = 76;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: collapsed ? compactWidth : EngiSidebar.width,
    child: RepaintBoundary(child: child),
  );
}
