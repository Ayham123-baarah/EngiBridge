import 'package:flutter/material.dart';
import 'engi_back_to_top.dart';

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
    // Keep the scrollable in the same element slot when loading becomes content.
    // Reparenting it under a new overlay can temporarily attach two positions.
    return EngiBackToTop(controller: _controller, enabled: widget.showBackToTop, child: scroll);
  });
}
