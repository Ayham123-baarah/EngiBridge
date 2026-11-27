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
    required this.onSell,
    required this.onStudents,
    required this.onCategory,
    required this.onSupplier,
    required this.productBuilder,
  });

  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> products;
  final VoidCallback onBrowse;
  final VoidCallback onSell;
  final VoidCallback onStudents;
  final ValueChanged<Object?> onCategory;
  final ValueChanged<String> onSupplier;
  final Widget Function(Map<String, dynamic>) productBuilder;

  @override
  State<EngiMarketplaceStorefront> createState() => _EngiMarketplaceStorefrontState();
}

class _EngiMarketplaceStorefrontState extends State<EngiMarketplaceStorefront> {
  bool _expanded = false;
  bool _newest = false;

  TextStyle? _heading(BuildContext context) => Theme.of(context)
      .textTheme.headlineSmall?.copyWith(
        fontFamily: 'EngiSerif', fontWeight: FontWeight.w700,
        color: EngiColors.primary);

  Widget _title(String title, String action, VoidCallback onTap) =>
      Row(children: [
        Expanded(child: Text(title, style: _heading(context))),
        TextButton(onPressed: onTap, child: Text(action)),
      ]);

  Widget _hero() => Card(
    margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias,
    color: EngiColors.surface,
    child: LayoutBuilder(builder: (context, area) {
      final wide = area.maxWidth >= 680;
      final copy = Padding(
        padding: EdgeInsets.all(wide ? 26 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('ENGIBRIDGE MARKETPLACE', style: TextStyle(
              color: EngiColors.muted, fontSize: 11,
              letterSpacing: 1.4, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Text('Find, source, and sell engineering components.',
              style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                fontFamily: 'EngiSerif', fontWeight: FontWeight.w700,
                color: EngiColors.primary, height: 1.12)),
            const SizedBox(height: 10),
            const Text('Electronic and mechanical parts from suppliers and fellow students.'),
            const SizedBox(height: 16),
            Wrap(spacing: 10, runSpacing: 10, children: [
              FilledButton.icon(
                onPressed: widget.onBrowse,
                style: FilledButton.styleFrom(backgroundColor: EngiColors.accent,
                  foregroundColor: EngiColors.accentInk),
                icon: const Icon(Icons.storefront_outlined, size: 18),
                label: const Text('Explore products')),
              OutlinedButton(onPressed: widget.onSell,
                child: const Text('Sell on EngiBridge')),
            ]),
          ],
        ),
      );
      final image = AspectRatio(
        aspectRatio: 16 / 9,
        child: Image.asset('assets/brand/workbench.webp',
          fit: BoxFit.cover, excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const Center(
            child: Icon(Icons.memory_outlined, size: 64))),
      );
      return wide
          ? Row(children: [
              Expanded(flex: 10, child: copy),
              Expanded(flex: 11, child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [Colors.transparent, Colors.white, Colors.white],
                  stops: [0, .18, 1]).createShader(bounds),
                child: image)),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [copy, image]);
    }),
  );

  Widget _category(Map<String, dynamic> cat) {
    final products = widget.products.where((p) =>
      p['category_id']?.toString() == cat['id']?.toString()).toList();
    final url = products.where((p) => p['image_url'] != null)
      .firstOrNull?['image_url']?.toString();
    const placeholder = Center(child: Icon(Icons.category_outlined,
      size: 32, color: EngiColors.muted));
    return Card(
      margin: EdgeInsets.zero, color: const Color(0xFFFFFBF3),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => widget.onCategory(cat['id']),
        child: Padding(padding: const EdgeInsets.all(8),
          child: Column(children: [
            SizedBox(height: 72, width: double.infinity,
              child: url == null || url.isEmpty ? placeholder
                : Image.network(url, fit: BoxFit.contain,
                    webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                    errorBuilder: (_, _, _) => placeholder)),
            const SizedBox(height: 8),
            SizedBox(height: 40, child: Center(
              child: Text(cat['name'].toString(), textAlign: TextAlign.center,
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)))),
            Text('${products.length} items',
              style: const TextStyle(fontSize: 11, color: EngiColors.muted)),
          ])),
      ),
    );
  }

  Widget _categories() => LayoutBuilder(builder: (context, area) {
    final cols = area.maxWidth >= 1000 ? 8 : area.maxWidth >= 700 ? 5
        : area.maxWidth >= 440 ? 3 : 2;
    final width = (area.maxWidth - (cols - 1) * 10) / cols;
    final shown = _expanded ? widget.categories : widget.categories.take(cols);
    return Wrap(spacing: 10, runSpacing: 10, children: [
      for (final cat in shown) SizedBox(width: width, child: _category(cat)),
    ]);
  });

  Widget _suppliers() {
    final suppliers = <String, int>{};
    for (final product in widget.products) {
      if (product['is_student_listing'] == true) continue;
      final name = product['supplier_name']?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      suppliers.update(name, (count) => count + 1, ifAbsent: () => 1);
    }
    if (suppliers.isEmpty) return const SizedBox.shrink();
    return Card(
      color: EngiColors.surface, margin: EdgeInsets.zero,
      child: Padding(padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Suppliers', style: _heading(context)),
          const SizedBox(height: 4),
          const Text('Browse components by supplier.'),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 12, children: [
            for (final entry in suppliers.entries)
              OutlinedButton.icon(
                onPressed: () => widget.onSupplier(entry.key),
                icon: const Icon(Icons.storefront_outlined),
                label: Text('${entry.key} · ${entry.value} items')),
          ]),
        ])),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preview = sortMarketplace(_newest ? widget.products
      : widget.products.where((p) => p['featured'] == true),
      MarketplaceSort.newest).take(3);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _hero(),
      const SizedBox(height: 24),
      _title('Shop by category', _expanded ? 'Show less' : 'View all',
        () => setState(() => _expanded = !_expanded)),
      const SizedBox(height: 8),
      if (widget.categories.isEmpty) const Text('No categories available.')
      else _categories(),
      const SizedBox(height: 24),
      _title(_newest ? 'New arrivals' : 'Featured products',
        'View all products', widget.onBrowse),
      Wrap(spacing: 8, runSpacing: 8, children: [
        ChoiceChip(label: const Text('Featured'), selected: !_newest,
          onSelected: (_) => setState(() => _newest = false)),
        ChoiceChip(label: const Text('New arrivals'), selected: _newest,
          onSelected: (_) => setState(() => _newest = true)),
        ActionChip(label: const Text('Student listings'), onPressed: widget.onStudents),
      ]),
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
      const SizedBox(height: 24),
      _suppliers(),
      const SizedBox(height: 24),
    ]);
  }
}
