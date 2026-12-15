import 'package:flutter/material.dart';

/// Keeps the underlying workspace mounted and delegates unsaved-change
/// protection to the editor's PopScope.
Future<T?> showEngiWorkspaceModal<T>(BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  double maxWidth = 900,
  double maxHeight = 820,
  bool fitContent = false,
}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: false,
    barrierLabel: title,
    barrierColor: Colors.black.withValues(alpha: .38),
    transitionDuration: reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
    pageBuilder: (routeContext, _, _) => LayoutBuilder(builder: (context, area) {
      final compact = area.maxWidth < 600 || area.maxHeight < 480;
      final height = (area.maxHeight - (compact ? 16 : 48)).clamp(0.0, maxHeight).toDouble();
      return Dialog(
        insetPadding: EdgeInsets.symmetric(horizontal: compact ? 8 : 24, vertical: compact ? 8 : 24),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(compact ? 12 : 20)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: height),
          child: SizedBox(width: maxWidth, height: fitContent ? null : height,
            child: Builder(builder: builder))),
      );
    }),
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(opacity: curved, child: SlideTransition(
        position: Tween(begin: const Offset(0, .025), end: Offset.zero).animate(curved),
        child: child));
    },
  );
}
