import 'package:flutter/material.dart';

import '../design_tokens.dart';
import '../../utils/marketplace_sort.dart';

/// Storefront previews use only the records already loaded by the catalog.
class EngiMarketplaceStorefront extends StatefulWidget {
  const EngiMarketplaceStorefront({
    super.key,
    required this.categories,
    required this.products,
    required this.onBrowse,
    required this.onStudents,
    required this.onCategory,
    required this.onSupplier,
    required this.productBuilder,
  });

  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> products;
  final VoidCallback onBrowse;
  final VoidCallback onStudents;
  final ValueChanged<Object?> onCategory;
  final ValueChanged<String> onSupplier;
  final Widget Function(Map<String, dynamic>) productBuilder;

  @override
  State<EngiMarketplaceStorefront> createState() =>
      _EngiMarketplaceStorefrontState();
}

class _EngiMarketplaceStorefrontState extends State<EngiMarketplaceStorefront> {
  bool _expanded = false;
  bool _newest = false;

  TextStyle? get _heading => Theme.of(context).textTheme.headlineSmall?.copyWith(
    fontFamily: 'EngiSerif', fontWeight: FontWeight.w700,
    color: EngiColors.primary,
  );

  Widget _sectionHeader(String title, String subtitle, Widget action) {
    final copy = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: _heading),
      const SizedBox(height: 4),
      Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
    ]);
    return LayoutBuilder(builder: (context, area) {
      if (area.maxWidth < 520) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [copy, const SizedBox(height: 8), action]);
      }
      return Row(children: [
        Expanded(child: copy), const SizedBox(width: 12), action,
      ]);
    });
  }

  Widget _link(String label, VoidCallback onTap) => TextButton.icon(
    onPressed: onTap,
    style: TextButton.styleFrom(foregroundColor: EngiColors.accentDark),
    iconAlignment: IconAlignment.end,
    icon: const Icon(Icons.arrow_forward, size: 17),
    label: Text(label),
  );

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
    return Card(
      margin: EdgeInsets.zero, color: EngiColors.surface,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.onCategory(cat['id']),
        child: Padding(padding: const EdgeInsets.all(8),
          child: Column(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(height: 104, width: double.infinity,
                child: ColoredBox(color: url == null ? EngiColors.surface : Colors.white,
                  child: url == null ? placeholder
                    : Padding(padding: const EdgeInsets.all(3),
                        child: Image.network(url, fit: BoxFit.contain,
                          webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                          errorBuilder: (_, _, _) => placeholder)))),
            ),
            const SizedBox(height: 8),
            SizedBox(height: 42 * MediaQuery.textScalerOf(context).scale(1),
              child: Center(child: Text(name, textAlign: TextAlign.center,
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)))),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Flexible(child: Text('$count ${count == 1 ? 'item' : 'items'}',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: EngiColors.muted))),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, size: 14, color: EngiColors.accentDark),
            ]),
          ])),
      ),
    );
  }

  Widget _categories() => LayoutBuilder(builder: (context, area) {
    final cols = area.maxWidth >= 1000 ? 6 : area.maxWidth >= 760 ? 5
        : area.maxWidth >= 520 ? 3 : 2;
    final width = (area.maxWidth - (cols - 1) * 12) / cols;
    final shown = _expanded ? widget.categories : widget.categories.take(cols);
    return Wrap(spacing: 12, runSpacing: 12, children: [
      for (final cat in shown) SizedBox(width: width, child: _category(cat)),
    ]);
  });

  Widget _previewTabs() => Wrap(spacing: 8, runSpacing: 8, children: [
    for (final tab in [('Featured', false), ('New arrivals', true)])
      ChoiceChip(
        label: Text(tab.$1), selected: _newest == tab.$2,
        showCheckmark: false, selectedColor: EngiColors.primary,
        backgroundColor: EngiColors.surface,
        labelStyle: TextStyle(color: _newest == tab.$2
          ? EngiColors.canvas : EngiColors.primary, fontWeight: FontWeight.w600),
        onSelected: (_) => setState(() => _newest = tab.$2)),
    ActionChip(
      label: const Text('Student listings'), onPressed: widget.onStudents,
      backgroundColor: EngiColors.surface),
  ]);

  Widget _supplierCard(String name, int count) => Card(
    margin: EdgeInsets.zero, color: EngiColors.surface,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => widget.onSupplier(name),
      child: Padding(padding: const EdgeInsets.all(12),
        child: Row(children: [
          const CircleAvatar(
            radius: 22, backgroundColor: EngiColors.primary,
            foregroundColor: EngiColors.canvas,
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
      const SizedBox(height: 4),
      const Text('Browse components by supplier.'),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, area) {
        final cols = area.maxWidth >= 1000 ? 3 : area.maxWidth >= 620 ? 2 : 1;
        final width = (area.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final entry in entries)
            SizedBox(width: width, child: _supplierCard(entry.key, entry.value)),
        ]);
      }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final preview = sortMarketplace(_newest ? widget.products
      : widget.products.where((p) => p['featured'] == true),
      MarketplaceSort.newest).take(3).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _sectionHeader('Shop by category', 'Browse the parts you need by type.',
        _link(_expanded ? 'Show less' : 'View all categories',
          () => setState(() => _expanded = !_expanded))),
      const SizedBox(height: 14),
      if (widget.categories.isEmpty) const Text('No categories available.')
      else _categories(),
      const SizedBox(height: 24),
      const Divider(height: 1, color: EngiColors.border),
      const SizedBox(height: 20),
      _sectionHeader('Discover components',
        _newest ? 'The latest additions to the marketplace.' : 'Selected components from the catalog.',
        _link('View all products', widget.onBrowse)),
      const SizedBox(height: 12),
      Align(alignment: Alignment.centerRight, child: _previewTabs()),
      const SizedBox(height: 12),
      if (preview.isEmpty) const Text('No products in this section yet.')
      else LayoutBuilder(builder: (context, area) {
        final cols = area.maxWidth >= 1000 ? 3 : area.maxWidth >= 680 ? 2 : 1;
        final width = (area.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final product in preview)
            SizedBox(width: width, child: widget.productBuilder(product)),
        ]);
      }),
      const SizedBox(height: 26),
      const Divider(height: 1, color: EngiColors.border),
      const SizedBox(height: 20),
      _suppliers(),
      const SizedBox(height: 24),
    ]);
  }
}
