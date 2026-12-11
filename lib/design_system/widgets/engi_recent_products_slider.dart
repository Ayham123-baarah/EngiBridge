import 'dart:async';

import 'package:flutter/material.dart';
import 'engi_product_card.dart';

/// Responsive, circular recent-product row. Moves one card at a time.
class EngiRecentProductsSlider extends StatelessWidget {
  const EngiRecentProductsSlider({super.key, required this.cards, required this.header,
    this.columnsForWidth, this.heightForWidth, this.showControls = false, this.autoplayInitially = true});
  final List<Widget> cards;
  final Widget header;
  final int Function(double)? columnsForWidth;
  final bool showControls;
  final bool autoplayInitially;
  final double Function(BuildContext, double)? heightForWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final columns = columnsForWidth?.call(area.maxWidth) ?? EngiProductCard.previewColumns(area.maxWidth);
    return _ProductLoop(
      key: ValueKey('$columns-${cards.length}'),
      columns: columns, cards: cards, header: header, width: area.maxWidth,
      heightForWidth: heightForWidth, showControls: showControls, autoplayInitially: autoplayInitially,
    );
  });
}

class _ProductLoop extends StatefulWidget {
  const _ProductLoop({super.key, required this.columns, required this.cards,
    required this.header, required this.width, this.heightForWidth, required this.showControls, required this.autoplayInitially});
  final int columns;
  final List<Widget> cards;
  final Widget header;
  final double width;
  final bool showControls;
  final bool autoplayInitially;
  final double Function(BuildContext, double)? heightForWidth;

  @override
  State<_ProductLoop> createState() => _ProductLoopState();
}

class _ProductLoopState extends State<_ProductLoop>
    with SingleTickerProviderStateMixin {
  static const _interval = Duration(seconds: 4);
  static const _duration = Duration(milliseconds: 500);
  static const _gap = 16.0;
  late final AnimationController _animation;
  Timer? _timer;
  int _first = 0;
  bool _moving = false;
  bool _hovered = false;
  bool _focused = false;
  late bool _paused = !widget.autoplayInitially;
  final Set<int> _pointers = {};

  bool get _canLoop => widget.cards.length > widget.columns;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(vsync: this, duration: _duration)
      ..addStatusListener((status) {
        if (status != AnimationStatus.completed || !mounted) return;
        setState(() {
          _first = (_first + 1) % widget.cards.length;
          _moving = false;
        });
        _animation.reset();
      });
    if (_canLoop) {
      _timer = Timer.periodic(_interval, (_) => _advance());
    }
  }

  void _advance() {
    if (!mounted || !_canLoop || _moving || _paused || _hovered || _focused ||
        _pointers.isNotEmpty || MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled || ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    final scroll = Scrollable.maybeOf(context)?.position;
    if (scroll?.isScrollingNotifier.value == true) return;
    final box = context.findRenderObject();
    if (box is RenderBox && box.attached && box.hasSize) {
      final bounds = box.localToGlobal(Offset.zero) & box.size;
      final viewport = Offset.zero & MediaQuery.sizeOf(context);
      if (!bounds.overlaps(viewport)) return;
    }
    setState(() => _moving = true);
    _animation.forward(from: 0);
  }

  void _step(int delta) {
    if (!_canLoop || _moving) return;
    if (delta > 0 && !MediaQuery.disableAnimationsOf(context)) {
      setState(() => _moving = true);
      _animation.forward(from: 0);
    } else {
      setState(() => _first = (_first + delta + widget.cards.length) % widget.cards.length);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final columns = widget.columns;
    final cardWidth = (widget.width - (columns - 1) * _gap) / columns;
    final step = cardWidth + _gap;
    final height = widget.heightForWidth?.call(context, cardWidth) ??
      EngiProductCard.previewHeight(context, cardWidth);
    final slots = columns + (_moving ? 1 : 0);
    final count = widget.cards.length;

    Widget slot(int i) {
      if (i >= count) return SizedBox(width: cardWidth);
      final index = (_first + i) % count;
      // Keep the incoming card out of focus traversal until it is visible.
      final card = i >= columns
        ? ExcludeFocus(child: ExcludeSemantics(child: IgnorePointer(
            child: widget.cards[index])))
        : widget.cards[index];
      return SizedBox(key: ValueKey(index), width: cardWidth, child: card);
    }

    final controls = DecoratedBox(decoration: BoxDecoration(
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(tooltip: _paused ? 'Resume automatic browsing' : 'Pause automatic browsing',
        onPressed: () => setState(() => _paused = !_paused),
        icon: Icon(_paused ? Icons.play_arrow : Icons.pause, size: 18),
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40)),
      IconButton(tooltip: 'Previous product', onPressed: _moving ? null : () => _step(-1),
        icon: const Icon(Icons.chevron_left, size: 20),
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40)),
      IconButton(tooltip: 'Next product', onPressed: _moving ? null : () => _step(1),
        icon: const Icon(Icons.chevron_right, size: 20),
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40)),
    ]));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.showControls && _canLoop && widget.width >= 900)
        Row(children: [Expanded(child: widget.header), const SizedBox(width: 12), controls])
      else ...[
        widget.header,
        if (widget.showControls && _canLoop) Align(alignment: Alignment.centerRight, child: controls),
      ],
      const SizedBox(height: 8),
      MouseRegion(
        onEnter: (_) => _hovered = true,
        onExit: (_) => _hovered = false,
        child: Focus(
          onFocusChange: (value) => _focused = value,
          canRequestFocus: false,
          child: Listener(
            onPointerDown: (event) => _pointers.add(event.pointer),
            onPointerUp: (event) => _pointers.remove(event.pointer),
            onPointerCancel: (event) => _pointers.remove(event.pointer),
            child: SizedBox(height: height + 16, child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: slots * step - _gap,
                maxWidth: slots * step - _gap,
                child: AnimatedBuilder(
                  animation: _animation,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(_moving ? -step * Curves.easeInOutCubic.transform(_animation.value) : 0, 0),
                    child: child,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      textDirection: TextDirection.ltr,
                      children: [
                        for (var i = 0; i < slots; i++) ...[
                          if (i > 0) const SizedBox(width: _gap),
                          slot(i),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            )),
          ),
        ),
      ),
    ]);
  }
}
