import 'package:flutter/material.dart';

/// Paint-only motion, shared across cards, navigation and calls to action.
class EngiHover extends StatefulWidget {
  const EngiHover({super.key, required this.child, this.scale = 1.025,
    this.lift = 0, this.shadow = false, this.scrollAware = false});
  final Widget child;
  final double scale;
  final double lift;
  final bool shadow;
  final bool scrollAware;

  @override
  State<EngiHover> createState() => _EngiHoverState();
}

class _EngiHoverState extends State<EngiHover> {
  bool _hovered = false;
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final active = _hovered && !reduced;
    final duration = reduced ? Duration.zero : const Duration(milliseconds: 180);
    return MouseRegion(
      onEnter: (_) {
        if (_hovered || reduced) return;
        if (widget.scrollAware &&
            Scrollable.maybeOf(context)?.position.isScrollingNotifier.value == true) {
          return;
        }
        setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: AnimatedSlide(
        offset: Offset(0, active ? -widget.lift : 0),
        duration: duration, curve: Curves.easeOut,
        child: AnimatedScale(
          scale: active ? widget.scale : 1,
          duration: duration, curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: duration,
            decoration: widget.shadow ? BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              boxShadow: active ? [
                BoxShadow(color: Theme.of(context).colorScheme.shadow.withValues(alpha: .16),
                  blurRadius: 22, offset: const Offset(0, 6)),
              ] : const [],
            ) : null,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
