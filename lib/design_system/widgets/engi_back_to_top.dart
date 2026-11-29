import 'package:flutter/material.dart';

/// Overlay stays inside the viewport; never adds a second scrollable.
class EngiBackToTop extends StatelessWidget {
  const EngiBackToTop({super.key, required this.controller, required this.child});
  final ScrollController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
    child,
    Positioned(right: 20, bottom: 20, child: AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final visible = controller.hasClients && controller.offset > 280;
        final reduced = MediaQuery.disableAnimationsOf(context);
        return IgnorePointer(ignoring: !visible, child: ExcludeSemantics(
          excluding: !visible, child: AnimatedSwitcher(
            duration: reduced ? Duration.zero : const Duration(milliseconds: 180),
            child: visible ? FloatingActionButton.small(
              heroTag: null, tooltip: 'Back to top',
              onPressed: () {
                if (!controller.hasClients) return;
                if (reduced) {
                  controller.jumpTo(0);
                } else {
                  controller.animateTo(0, duration: const Duration(milliseconds: 350),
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
