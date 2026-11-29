import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// One-time, paint-only entrance as a section reaches the viewport.
/// Content remains laid out and accessible even before the animation.
class EngiReveal extends StatefulWidget {
  const EngiReveal({super.key, required this.child, this.duration = const Duration(milliseconds: 320)});
  final Widget child;
  final Duration duration;

  @override
  State<EngiReveal> createState() => _EngiRevealState();
}

class _EngiRevealState extends State<EngiReveal> {
  ScrollPosition? _position;
  bool _shown = false;
  bool _scheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _position) {
      _position?.removeListener(_scheduleCheck);
      _position = position;
      _position?.addListener(_scheduleCheck);
    }
    _scheduleCheck();
  }

  void _scheduleCheck() {
    if (_shown || _scheduled || !mounted) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted || _shown) return;
      final render = context.findRenderObject();
      final position = _position;
      final viewport = render == null ? null : RenderAbstractViewport.maybeOf(render);
      if (MediaQuery.disableAnimationsOf(context) || position == null || viewport == null) {
        setState(() => _shown = true);
        return;
      }
      if (render == null || !position.hasContentDimensions || !render.attached) return;
      final start = viewport.getOffsetToReveal(render, 0).offset;
      final end = viewport.getOffsetToReveal(render, 1).offset + position.viewportDimension;
      if (start <= position.pixels + position.viewportDimension &&
          end >= position.pixels) {
        setState(() => _shown = true);
      }
    });
  }

  @override
  void dispose() {
    _position?.removeListener(_scheduleCheck);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    _scheduleCheck();
    return AnimatedOpacity(
      opacity: _shown || reduced ? 1 : .68,
      duration: reduced ? Duration.zero : widget.duration,
      curve: Curves.easeOut,
      child: AnimatedSlide(
        offset: _shown || reduced ? Offset.zero : const Offset(0, .025),
        duration: reduced ? Duration.zero : widget.duration,
        curve: Curves.easeOutCubic, child: widget.child,
      ),
    );
  }
}
