import 'package:flutter/material.dart';

/// The page owns the viewport; width limits and padding belong INSIDE it.
/// Use one primary vertical scrollbar per page, at the outer right edge.
class EngiPageScroll extends StatefulWidget {
  const EngiPageScroll({super.key, required this.child, this.maxWidth = 1180,
    this.padding = const EdgeInsets.all(16), this.centerVertically = false, this.showBackToTop = false});
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;
  final bool centerVertically;
  final bool showBackToTop;

  @override
  State<EngiPageScroll> createState() => _EngiPageScrollState();
}
class _EngiPageScrollState extends State<EngiPageScroll> {
  final _controller = ScrollController();
  bool _canReturn = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_trackOffset);
  }

  void _trackOffset() {
    if (!widget.showBackToTop || !_controller.hasClients) return;
    final visible = _controller.offset > 280;
    if (visible != _canReturn) setState(() => _canReturn = visible);
  }

  void _goTop() {
    if (!_controller.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpTo(0);
    } else {
      _controller.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    }
  }
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, viewport) {
    final padding = widget.padding.resolve(Directionality.of(context));
    final scroll = ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: Scrollbar(
        controller: _controller, scrollbarOrientation: ScrollbarOrientation.right,
        child: SingleChildScrollView(
          controller: _controller, primary: false, padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: widget.centerVertically
              ? (viewport.maxHeight - padding.vertical).clamp(0.0, double.infinity).toDouble() : 0),
            child: Align(alignment: widget.centerVertically ? Alignment.center : Alignment.topCenter,
              child: ConstrainedBox(constraints: BoxConstraints(maxWidth: widget.maxWidth),
                child: SizedBox(width: double.infinity, child: widget.child))),
          ),
        ),
      ),
    );
    if (!widget.showBackToTop) return scroll;
    return Stack(fit: StackFit.expand, children: [
      scroll,
      Positioned(right: 20, bottom: 20, child: IgnorePointer(
        ignoring: !_canReturn, child: ExcludeSemantics(excluding: !_canReturn,
          child: AnimatedOpacity(opacity: _canReturn ? 1 : 0,
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
            child: _canReturn ? FloatingActionButton.small(
              heroTag: null, tooltip: 'Back to top', onPressed: _goTop,
              child: const Icon(Icons.keyboard_arrow_up),
            ) : const SizedBox.shrink(),
          ),
        ),
      )),
    ]);
  });
}
