import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'engi_product_card.dart';
import 'engi_hover.dart';
import 'engi_category_art.dart';
import 'engi_recent_products_slider.dart';
import '../../utils/marketplace_sort.dart';

/// Storefront previews use only the records already loaded by the catalog.
class EngiMarketplaceStorefront extends StatefulWidget {
  const EngiMarketplaceStorefront({
    super.key,
    required this.categories,
    required this.products,
    required this.onBrowse,
    required this.onCategory,
    required this.productBuilder,
  });

  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> products;
  final VoidCallback onBrowse;
  final ValueChanged<Object?> onCategory;
  final Widget Function(Map<String, dynamic>, bool horizontal) productBuilder;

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

  Widget _sectionHeader(String title, Widget action) =>
      Row(children: [
        Expanded(child: Text(title, style: _heading)),
        Flexible(child: Align(alignment: Alignment.centerRight, child: action)),
      ]);

  Widget _productHeader() => _sectionHeader(
    'Browse components', _link('View all products', widget.onBrowse),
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
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(EngiRadius.md),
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
              const Icon(Icons.arrow_forward, color: EngiColors.accentDark, size: 16),
            ])),
        ]),
      ),
    );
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

  Widget _previewGrid(List<Map<String, dynamic>> preview) => LayoutBuilder(builder: (context, area) {
        final horizontal = area.maxWidth < 620;
        final cols = EngiProductCard.previewColumns(area.maxWidth);
        final width = (area.maxWidth - (cols - 1) * 16) / cols;
        final height = EngiProductCard.previewHeight(context, width);
        return Wrap(spacing: 16, runSpacing: 16, children: [
          for (final product in preview)
            SizedBox(
              width: width,
              height: horizontal ? null : height,
              child: widget.productBuilder(product, horizontal),
            ),
        ]);
      });

  @override
  Widget build(BuildContext context) {
    final newest = sortMarketplace(widget.products, MarketplaceSort.newest);
    // The default preview showcases both sources in ONE grid when available.
    // Full catalog browsing owns source, featured, and sorting controls.
    final students = newest.where((p) => p['is_student_listing'] == true).toList();
    final suppliers = newest.where((p) => p['is_student_listing'] != true).toList();
    final mixed = <Map<String, dynamic>>[
      for (var i = 0; i < 4; i++) ...[
        if (i < students.length) students[i],
        if (i < suppliers.length) suppliers[i],
      ],
    ];
    final preview = mixed.take(4).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: EngiColors.surface,
          borderRadius: BorderRadius.circular(EngiRadius.lg),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LayoutBuilder(builder: (context, area) {
              if (MediaQuery.disableAnimationsOf(context) ||
                  widget.categories.length <= _categoryColumns(area.maxWidth)) {
                return Text('Browse by category', style: _heading);
              }
              return _sectionHeader('Browse by category',
                _link(_expanded ? 'Show less' : 'View all categories',
                  () => setState(() => _expanded = !_expanded)));
            }),
            const SizedBox(height: 12),
            if (widget.categories.isEmpty) const Text('No categories available.')
            else _categories(),
          ]),
        ),
      ),
      const SizedBox(height: 24),
      _productHeader(),
      const SizedBox(height: 12),
      if (preview.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(24),
        child: Center(child: Text('No products in this section yet.'))))
      else _previewGrid(preview),
      const SizedBox(height: 24),
    ]);
  }
}
