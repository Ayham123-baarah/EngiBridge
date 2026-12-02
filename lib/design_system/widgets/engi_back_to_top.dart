import 'package:flutter/material.dart';

/// Overlay stays inside the viewport; never adds a second scrollable.
class EngiBackToTop extends StatelessWidget {
  const EngiBackToTop({super.key, required this.controller, required this.child, this.enabled = true});
  final ScrollController controller;
  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
    child,
    Positioned(right: 20, bottom: 20, child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        // A controller can temporarily have multiple positions during rebuilds.
        // offset and position assert unless exactly one position is attached.
        final position = controller.positions.length == 1 ? controller.positions.single : null;
        final visible = enabled && position != null && position.hasContentDimensions && position.pixels > 280;
        final reduced = MediaQuery.disableAnimationsOf(context);
        return IgnorePointer(ignoring: !visible, child: ExcludeSemantics(
          excluding: !visible, child: AnimatedSwitcher(
            duration: reduced ? Duration.zero : const Duration(milliseconds: 180),
            child: visible ? FloatingActionButton.small(
              heroTag: null, tooltip: 'Back to top',
              onPressed: () {
                if (!enabled || controller.positions.length != 1) return;
                final current = controller.positions.single;
                if (!current.hasContentDimensions) return;
                if (reduced) {
                  current.jumpTo(current.minScrollExtent);
                } else {
                  current.animateTo(current.minScrollExtent, duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic);
                }
              },
              child: const Icon(Icons.keyboard_arrow_up),
            ) : const SizedBox.shrink(),
          ),
        ));
      },
    )),
  ]);
}
