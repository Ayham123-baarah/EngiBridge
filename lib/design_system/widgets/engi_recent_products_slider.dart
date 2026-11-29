import 'package:flutter/material.dart';
import 'engi_product_card.dart';

/// Manual, responsive, paged row. No timer or nested vertical scroll.
class EngiRecentProductsSlider extends StatelessWidget {
  const EngiRecentProductsSlider({super.key, required this.cards, required this.header});
  final List<Widget> cards;
  final Widget header;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final columns = EngiProductCard.previewColumns(area.maxWidth);
    return _ProductPages(
      key: ValueKey('$columns-${cards.length}'),
      columns: columns, cards: cards, header: header, width: area.maxWidth,
    );
  });
}

class _ProductPages extends StatefulWidget {
  const _ProductPages({super.key, required this.columns, required this.cards,
    required this.header, required this.width});
  final int columns;
  final List<Widget> cards;
  final Widget header;
  final double width;

  @override
  State<_ProductPages> createState() => _ProductPagesState();
}

class _ProductPagesState extends State<_ProductPages> {
  final _controller = PageController();
  int _page = 0;
  int get _pages => (widget.cards.length / widget.columns).ceil();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _move(int delta) {
    if (!_controller.hasClients) return;
    final next = (_page + delta).clamp(0, _pages - 1).toInt();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(next);
    } else {
      _controller.animateToPage(next, duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final columns = widget.columns;
    final width = (widget.width - (columns - 1) * 16) / columns;
    final height = EngiProductCard.previewHeight(context, width);
    final navigation = Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(tooltip: 'Previous recent products',
        onPressed: _page > 0 ? () => _move(-1) : null,
        icon: const Icon(Icons.chevron_left)),
      IconButton(tooltip: 'Next recent products',
        onPressed: _page + 1 < _pages ? () => _move(1) : null,
        icon: const Icon(Icons.chevron_right)),
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.width >= 720)
        Row(children: [Expanded(child: widget.header), if (_pages > 1) navigation])
      else ...[
        widget.header,
        if (_pages > 1) Align(alignment: Alignment.centerRight, child: navigation),
      ],
      const SizedBox(height: 8),
      SizedBox(height: height + 16, child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: PageView.builder(
          controller: _controller, itemCount: _pages,
          onPageChanged: (page) => setState(() => _page = page),
          itemBuilder: (context, page) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              for (var i = 0; i < columns; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                Expanded(child: page * columns + i < widget.cards.length
                  ? widget.cards[page * columns + i] : const SizedBox.shrink()),
              ],
            ]),
          ),
        ),
      )),
    ]);
  }
}
