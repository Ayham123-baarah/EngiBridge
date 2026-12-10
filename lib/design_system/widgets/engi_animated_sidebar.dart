import 'package:flutter/material.dart';

import '../design_tokens.dart';

/// Animate the workspace width, keeping the navigation child at its intended
/// layout width so labels never overflow during the transition.
class EngiAnimatedSidebar extends StatelessWidget {
  const EngiAnimatedSidebar({super.key, required this.collapsed,
    required this.child});
  final bool collapsed;
  final Widget child;

  static const double compactWidth = 76;

  @override
  Widget build(BuildContext context) {
    final width = collapsed ? compactWidth : EngiSidebar.width;
    return AnimatedContainer(
      width: width,
      duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero : const Duration(milliseconds: 240),
      curve: Curves.easeInOutCubic,
      color: EngiColors.primary,
      child: ClipRect(child: OverflowBox(
        alignment: Alignment.centerLeft,
        minWidth: width, maxWidth: width,
        child: child,
      )),
    );
  }
}
