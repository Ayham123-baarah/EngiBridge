import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'engi_hover.dart';
import 'engi_category_art.dart';
import 'engi_recent_products_slider.dart';

/// Storefront previews use only the records already loaded by the catalog.
class EngiMarketplaceStorefront extends StatefulWidget {
  const EngiMarketplaceStorefront({
    super.key,
    required this.categories,
    required this.products,
    this.selectedCategory,
    required this.onCategory,
  });

  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> products;
  final int? selectedCategory;
  final ValueChanged<Object?> onCategory;

  @override
  State<EngiMarketplaceStorefront> createState() =>
      _EngiMarketplaceStorefrontState();
}

class _EngiMarketplaceStorefrontState extends State<EngiMarketplaceStorefront> {
  bool _expanded = false;

  TextStyle? get _heading => Theme.of(context).textTheme.headlineSmall?.copyWith(
    fontFamily: 'EngiSerif', fontWeight: FontWeight.w700,
    color: EngiColors.primary,
  );

  Widget _link(String label, VoidCallback onTap) => EngiHover(child: TextButton.icon(
    onPressed: onTap,
    style: TextButton.styleFrom(foregroundColor: EngiColors.accentDark),
    iconAlignment: IconAlignment.end,
    icon: const Icon(Icons.arrow_forward, size: 17),
    label: Text(label),
  ));

  Widget _category(Map<String, dynamic> cat) {
    final name = cat['name'].toString();
    final count = widget.products.where((product) =>
      product['category_id'] != null &&
      product['category_id'].toString() == cat['id'].toString()).length;
    final theme = Theme.of(context);
    final selected = widget.selectedCategory?.toString() == cat['id'].toString();
    return Semantics(selected: selected, button: true, child: Material(
      color: selected ? EngiColors.accent.withValues(alpha: .12) : theme.colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.md),
        side: BorderSide(color: selected ? EngiColors.accentDark : Colors.transparent, width: 2)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: () => widget.onCategory(cat['id']),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AspectRatio(aspectRatio: 1.8,
            child: ClipRect(child: EngiCategoryArt(name: name))),
          Padding(padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(height: 34 * MediaQuery.textScalerOf(context).scale(1),
                  child: Align(alignment: Alignment.centerLeft, child: Text(name,
                    maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)))),
                const SizedBox(height: 3),
                Text('$count ${count == 1 ? 'item' : 'items'}',
                  style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ])),
              const SizedBox(width: 4),
              Icon(selected ? Icons.check_circle : Icons.arrow_forward, color: EngiColors.accentDark, size: 16),
            ])),
        ]),
      ),
    ));
  }

  int _categoryColumns(double width) => width >= 1000 ? 5 : width >= 760 ? 4
    : width >= 520 ? 3 : 2;

  double _categoryHeight(BuildContext context, double width) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return width / 1.8 + 30 + 58 * scale;
  }

  Widget _categories() => LayoutBuilder(builder: (context, area) {
    final cols = _categoryColumns(area.maxWidth);
    final all = _expanded || MediaQuery.disableAnimationsOf(context);
    final cards = [
      for (final cat in widget.categories)
        EngiHover(key: ValueKey(cat['id']), scale: 1.015, lift: .01,
          shadow: true, child: _category(cat)),
    ];
    if (!all && cards.length > cols) {
      return EngiRecentProductsSlider(
        header: const SizedBox.shrink(),
        cards: cards,
        columnsForWidth: _categoryColumns,
        heightForWidth: _categoryHeight,
      );
    }
    final width = (area.maxWidth - (cols - 1) * 16) / cols;
    return Wrap(spacing: 16, runSpacing: 12, children: [
      for (final card in cards) SizedBox(width: width, child: card),
    ]);
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: EngiColors.surface,
        borderRadius: BorderRadius.circular(EngiRadius.lg)),
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          LayoutBuilder(builder: (context, area) {
            final canExpand = !MediaQuery.disableAnimationsOf(context) &&
              widget.categories.length > _categoryColumns(area.maxWidth);
            final actions = Wrap(spacing: 8, runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center, children: [
                ChoiceChip(label: const Text('All components'),
                  selected: widget.selectedCategory == null,
                  onSelected: (_) => widget.onCategory(null)),
                if (canExpand) _link(_expanded ? 'Show less' : 'View all categories',
                  () => setState(() => _expanded = !_expanded)),
              ]);
            return area.maxWidth >= 760
              ? Row(children: [Expanded(child: Text('Browse by category', style: _heading)), actions])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Browse by category', style: _heading),
                  const SizedBox(height: 8), actions,
                ]);
          }),
          const SizedBox(height: 8),
          if (widget.categories.isEmpty) const Text('No categories available.')
          else _categories(),
        ])),
    );
  }
}
