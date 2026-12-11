import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart';
import 'engi_product_card.dart';
import 'engi_carousel_clock.dart';

/// Responsive, circular recent-product row. Moves one card at a time.
class EngiRecentProductsSlider extends StatelessWidget {
  const EngiRecentProductsSlider({super.key, required this.cards, required this.header,
    this.columnsForWidth, this.heightForWidth, this.showControls = false, this.showNavigationArrows = true, this.autoplayInitially = true, this.clock});
  final List<Widget> cards;
  final Widget header;
  final int Function(double)? columnsForWidth;
  final bool showControls;
  final bool showNavigationArrows;
  final bool autoplayInitially;
  final EngiCarouselClock? clock;
  final double Function(BuildContext, double)? heightForWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final columns = columnsForWidth?.call(area.maxWidth) ?? EngiProductCard.previewColumns(area.maxWidth);
    return _ProductLoop(
      key: ValueKey('$columns-${cards.length}'),
      columns: columns, cards: cards, header: header, width: area.maxWidth,
      heightForWidth: heightForWidth, showControls: showControls, showNavigationArrows: showNavigationArrows,
      autoplayInitially: autoplayInitially, clock: clock,
    );
  });
}

class _ProductLoop extends StatefulWidget {
  const _ProductLoop({super.key, required this.columns, required this.cards,
    required this.header, required this.width, this.heightForWidth, required this.showControls, required this.showNavigationArrows, required this.autoplayInitially, required this.clock});
  final int columns;
  final List<Widget> cards;
  final Widget header;
  final double width;
  final bool showControls;
  final bool showNavigationArrows;
  final bool autoplayInitially;
  final EngiCarouselClock? clock;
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
  double _dragDistance = 0;

  bool get _canLoop => widget.cards.length > widget.columns;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(vsync: this, duration: widget.clock == null ? _duration : EngiCarouselClock.transitionDuration)
      ..addStatusListener((status) {
        if (status != AnimationStatus.completed || !mounted) return;
        setState(() {
          _first = (_first + 1) % widget.cards.length;
          _moving = false;
        });
        _animation.reset();
      });
    _attachClock();
  }

  bool _isBusy() => _canLoop && (_moving || _paused || _hovered || _focused || _pointers.isNotEmpty);

  void _attachClock() {
    if (!_canLoop) return;
    final clock = widget.clock;
    if (clock != null) {
      clock.attach(_advance, isBusy: _isBusy);
    } else {
      _timer = Timer.periodic(_interval, (_) => _advance());
    }
  }

  @override
  void didUpdateWidget(covariant _ProductLoop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clock != widget.clock) {
      oldWidget.clock?.detach(_advance);
      _timer?.cancel();
      _animation.duration = widget.clock == null ? _duration : EngiCarouselClock.transitionDuration;
      _attachClock();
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
    widget.clock?.detach(_advance);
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
      if (widget.showNavigationArrows) IconButton(tooltip: 'Previous product', onPressed: _moving ? null : () => _step(-1),
        icon: const Icon(Icons.chevron_left, size: 20),
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40)),
      if (widget.showNavigationArrows) IconButton(tooltip: 'Next product', onPressed: _moving ? null : () => _step(1),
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
          onKeyEvent: (_, event) {
            if (widget.showNavigationArrows || !_canLoop || event is! KeyDownEvent) {
              return KeyEventResult.ignored;
            }
            if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
              _step(-1);
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
              _step(1);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Listener(
            onPointerDown: (event) => _pointers.add(event.pointer),
            onPointerUp: (event) => _pointers.remove(event.pointer),
            onPointerCancel: (event) => _pointers.remove(event.pointer),
            child: Semantics(
              customSemanticsActions: !widget.showNavigationArrows && _canLoop ? {
                const CustomSemanticsAction(label: 'Previous product'): () => _step(-1),
                const CustomSemanticsAction(label: 'Next product'): () => _step(1),
              } : null,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: _canLoop && !widget.showNavigationArrows
                  ? (_) => _dragDistance = 0 : null,
                onHorizontalDragUpdate: _canLoop && !widget.showNavigationArrows
                  ? (details) => _dragDistance += details.primaryDelta ?? 0 : null,
                onHorizontalDragEnd: _canLoop && !widget.showNavigationArrows
                  ? (details) {
                      final velocity = details.primaryVelocity ?? 0;
                      final distance = _dragDistance;
                      _dragDistance = 0;
                      if (distance.abs() >= 42 || (distance.abs() >= 16 && velocity.abs() >= 450)) {
                        _step(distance < 0 ? 1 : -1);
                      }
                    } : null,
                onHorizontalDragCancel: () => _dragDistance = 0,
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
        ),
      ),
    ]);
  }
}
