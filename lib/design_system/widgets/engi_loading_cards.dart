import 'package:flutter/material.dart';
import '../design_tokens.dart';
import 'engi_product_card.dart';

/// Static skeletons avoid a permanent animation loop while the network is busy.
class EngiLoadingCards extends StatelessWidget {
  const EngiLoadingCards({super.key});

  Widget _bar(double width, double height) => Container(width: width, height: height,
    decoration: BoxDecoration(color: EngiColors.border.withValues(alpha: .24),
      borderRadius: BorderRadius.circular(6)));

  Widget _card(BuildContext context, double width, bool horizontal) {
    final image = Container(height: horizontal ? 88 : 146,
      width: horizontal ? 88 : double.infinity,
      decoration: BoxDecoration(color: EngiColors.border.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(8)));
    final content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _bar(88, 10), const SizedBox(height: 10),
      _bar(double.infinity, 15), const SizedBox(height: 8),
      _bar(64, 11), const SizedBox(height: 16), _bar(48, 16),
    ]);
    return SizedBox(width: width,
      height: horizontal ? null : EngiProductCard.previewHeight(context, width),
      child: Card(margin: EdgeInsets.zero,
        child: Padding(padding: const EdgeInsets.all(12),
          child: horizontal ? Row(children: [
            image, const SizedBox(width: 12), Expanded(child: content),
          ]) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            image, const SizedBox(height: 12), content,
          ]))));
  }

  @override
  Widget build(BuildContext context) => Semantics(label: 'Loading recently added components',
    child: ExcludeSemantics(child: LayoutBuilder(builder: (context, area) {
      final horizontal = area.maxWidth < 620;
      final cols = EngiProductCard.previewColumns(area.maxWidth);
      final width = (area.maxWidth - (cols - 1) * 16) / cols;
      return Wrap(spacing: 16, runSpacing: 16, children: [
        for (var i = 0; i < (horizontal ? 2 : cols); i++)
          _card(context, width, horizontal),
      ]);
    })));
}
