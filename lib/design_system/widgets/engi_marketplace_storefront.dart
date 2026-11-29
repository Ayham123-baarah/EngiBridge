import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'engi_product_card.dart';
import 'engi_hover.dart';
import '../../utils/marketplace_sort.dart';

enum _PreviewMode { all, featured, newest }

/// Storefront previews use only the records already loaded by the catalog.
class EngiMarketplaceStorefront extends StatefulWidget {
  const EngiMarketplaceStorefront({
    super.key,
    required this.categories,
    required this.products,
    required this.onBrowse,
    this.onBrowseFeatured,
    required this.onCategory,
    required this.onSupplier,
    required this.productBuilder,
  });

  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> products;
  final VoidCallback onBrowse;
  final VoidCallback? onBrowseFeatured;
  final ValueChanged<Object?> onCategory;
  final ValueChanged<String> onSupplier;
  final Widget Function(Map<String, dynamic>, bool horizontal) productBuilder;

  @override
  State<EngiMarketplaceStorefront> createState() =>
      _EngiMarketplaceStorefrontState();
}

class _EngiMarketplaceStorefrontState extends State<EngiMarketplaceStorefront> {
  bool _expanded = false;
  _PreviewMode _mode = _PreviewMode.all;

  TextStyle? get _heading => Theme.of(context).textTheme.headlineSmall?.copyWith(
    fontFamily: 'EngiSerif', fontWeight: FontWeight.w700,
    color: EngiColors.primary,
  );

  Widget _sectionHeader(String title, Widget action) =>
      Row(children: [
        Expanded(child: Text(title, style: _heading)),
        Flexible(child: Align(alignment: Alignment.centerRight, child: action)),
      ]);

  Widget _productHeader() => LayoutBuilder(builder: (context, area) {
    final title = Text(switch (_mode) {
      _PreviewMode.all => 'Browse components',
      _PreviewMode.featured => 'Featured products',
      _PreviewMode.newest => 'New arrivals',
    }, style: _heading);
    final featured = _mode == _PreviewMode.featured && widget.onBrowseFeatured != null;
    final action = _link(featured ? 'View featured products' : 'View all products',
      featured ? widget.onBrowseFeatured! : widget.onBrowse);
    if (area.maxWidth >= 1050 &&
        MediaQuery.textScalerOf(context).scale(14) <= 16) {
      return Row(children: [
        Expanded(child: title),
        _previewTabs(),
        const SizedBox(width: 12),
        action,
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [Expanded(child: title), Flexible(child: action)]),
      const SizedBox(height: 6),
      _previewTabs(),
    ]);
  });

  Widget _link(String label, VoidCallback onTap) => EngiHover(child: TextButton.icon(
    onPressed: onTap,
    style: TextButton.styleFrom(foregroundColor: EngiColors.accentDark),
    iconAlignment: IconAlignment.end,
    icon: const Icon(Icons.arrow_forward, size: 17),
    label: Text(label),
  ));

  IconData _categoryIcon(String name) {
    final n = name.toLowerCase();
    if (n.contains('arduino') || n.contains('microcontroller')) return Icons.memory;
    if (n.contains('sensor')) return Icons.sensors;
    if (n.contains('motor')) return Icons.settings_outlined;
    if (n.contains('power')) return Icons.battery_charging_full;
    if (n.contains('communication')) return Icons.wifi;
    if (n.contains('display')) return Icons.monitor;
    if (n.contains('wire')) return Icons.cable;
    return Icons.category_outlined;
  }

  Widget _category(Map<String, dynamic> cat) {
    final name = cat['name'].toString();
    final products = widget.products.where((p) =>
      p['category_id']?.toString() == cat['id']?.toString()).toList();
    final photographed = products.where((p) =>
      (p['image_url']?.toString() ?? '').isNotEmpty).toList();
    // Prefer an identifiable component when one exists within the category.
    final lower = name.toLowerCase();
    final terms = lower.contains('sensor') ? ['ultrasonic', 'hc-sr04']
      : lower.contains('microcontroller') ? ['arduino uno', 'esp32']
      : lower.contains('motor') && !lower.contains('driver') ? ['stepper', 'servo']
      : lower.contains('mechanical') ? ['bearing']
      : lower.contains('display') ? ['lcd', 'oled'] : <String>[];
    final preferred = photographed.where((p) => terms.any((term) =>
      p['name'].toString().toLowerCase().contains(term))).firstOrNull;
    final url = (preferred ?? photographed.firstOrNull)?['image_url']?.toString();
    final placeholder = Center(child: Icon(_categoryIcon(name),
      size: 44, color: EngiColors.primary));
    final count = products.length;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(EngiRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.onCategory(cat['id']),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(EngiRadius.sm),
              child: SizedBox(
                height: 96, width: double.infinity,
                child: ColoredBox(
                  color: Colors.white,
                  child: url == null ? placeholder : Padding(
                    padding: const EdgeInsets.all(5),
                    child: Image.network(url, fit: BoxFit.contain,
                      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                      errorBuilder: (_, _, _) => placeholder),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(height: 36 * MediaQuery.textScalerOf(context).scale(1),
              child: Center(child: Text(name, textAlign: TextAlign.center,
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)))),
            const SizedBox(height: 2),
            Text('$count ${count == 1 ? 'item' : 'items'}',
              style: const TextStyle(fontSize: 11, color: EngiColors.muted)),
          ]),
        ),
      ),
    );
  }

  Widget _categories() => LayoutBuilder(builder: (context, area) {
    final cols = area.maxWidth >= 1000 ? 7 : area.maxWidth >= 760 ? 5
        : area.maxWidth >= 520 ? 3 : 2;
    final width = (area.maxWidth - (cols - 1) * 12) / cols;
    final shown = _expanded ? widget.categories : widget.categories.take(cols);
    return Wrap(spacing: 12, runSpacing: 12, children: [
      for (final cat in shown) SizedBox(width: width, child: EngiHover(scale: 1.025, lift: .015, shadow: true, child: _category(cat))),
    ]);
  });

  Widget _previewTabs() => Wrap(spacing: 6, runSpacing: 6, children: [
    for (final tab in [
      ('All products', _PreviewMode.all),
      ('Featured', _PreviewMode.featured),
      ('New arrivals', _PreviewMode.newest),
    ])
      EngiHover(scale: 1.02, child: ChoiceChip(
        label: Text(tab.$1), selected: _mode == tab.$2,
        showCheckmark: false, selectedColor: EngiColors.accent,
        backgroundColor: const Color(0xFFFFFBF3),
        labelStyle: TextStyle(color: _mode == tab.$2
          ? EngiColors.accentInk : EngiColors.primary, fontWeight: FontWeight.w600),
        onSelected: (_) => setState(() => _mode = tab.$2))),
  ]);

  Widget _supplierCard(String name, int count) => Card(
    margin: EdgeInsets.zero, color: const Color(0xFFFFFBF3),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => widget.onSupplier(name),
      child: Padding(padding: const EdgeInsets.all(12),
        child: Row(children: [
          const CircleAvatar(
            radius: 20, backgroundColor: EngiColors.surface,
            foregroundColor: EngiColors.primary,
            child: Icon(Icons.storefront_outlined, size: 22)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('$count ${count == 1 ? 'component' : 'components'}',
                style: Theme.of(context).textTheme.bodySmall),
            ])),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_right, color: EngiColors.accentDark, size: 20),
        ])),
    ),
  );

  Widget _suppliers() {
    final suppliers = <String, int>{};
    for (final product in widget.products) {
      if (product['is_student_listing'] == true) continue;
      final name = product['supplier_name']?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      suppliers.update(name, (count) => count + 1, ifAbsent: () => 1);
    }
    if (suppliers.isEmpty) return const SizedBox.shrink();
    final entries = suppliers.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Suppliers', style: _heading),
      const SizedBox(height: 10),
      LayoutBuilder(builder: (context, area) {
        final maxCols = area.maxWidth >= 1000 ? 3 : area.maxWidth >= 620 ? 2 : 1;
        final cols = entries.length < maxCols ? entries.length : maxCols;
        final width = (area.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final entry in entries)
            SizedBox(width: width, child: EngiHover(child: _supplierCard(entry.key, entry.value))),
        ]);
      }),
    ]);
  }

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
    // New arrivals remains strictly chronological across both sources.
    final students = newest.where((p) => p['is_student_listing'] == true).toList();
    final suppliers = newest.where((p) => p['is_student_listing'] != true).toList();
    final mixed = <Map<String, dynamic>>[
      for (var i = 0; i < 4; i++) ...[
        if (i < students.length) students[i],
        if (i < suppliers.length) suppliers[i],
      ],
    ];
    final preview = switch (_mode) {
      _PreviewMode.all => mixed.take(4).toList(),
      _PreviewMode.featured => newest.where((p) => p['featured'] == true).take(4).toList(),
      _PreviewMode.newest => newest.take(4).toList(),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: EngiColors.surface,
          borderRadius: BorderRadius.circular(EngiRadius.lg),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _sectionHeader('Shop by category',
              _link(_expanded ? 'Show less' : 'View all categories',
                () => setState(() => _expanded = !_expanded))),
            const SizedBox(height: 8),
            if (widget.categories.isEmpty) const Text('No categories available.')
            else _categories(),
          ]),
        ),
      ),
      const SizedBox(height: 24),
      _productHeader(),
      const SizedBox(height: 12),
      if (preview.isEmpty) const Text('No products in this section yet.')
      else _previewGrid(preview),
      const SizedBox(height: 24),
      _suppliers(),
      const SizedBox(height: 24),
    ]);
  }
}
