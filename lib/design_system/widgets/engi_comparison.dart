import 'package:flutter/material.dart';
import '../../services/comparison_store.dart';
import '../design_tokens.dart';

class ComparisonScope extends InheritedWidget {
  const ComparisonScope({super.key, required this.store, required super.child});
  final ComparisonStore store;
  static ComparisonStore? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ComparisonScope>()?.store;
  @override
  bool updateShouldNotify(ComparisonScope oldWidget) => store != oldWidget.store;
}

class CompareProductButton extends StatelessWidget {
  const CompareProductButton({super.key, required this.store, required this.item,
    this.compact = false});
  final ComparisonStore store;
  final ComparisonSelection item;
  final bool compact;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store, builder: (context, _) {
      final selected = store.contains(item.key);
      final label = selected ? 'Remove from comparison' : 'Add to comparison';
      void toggle() {
        if (!store.toggle(item)) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Compare up to four components. Remove one to add another.')));
        }
      }
      final icon = Icon(selected ? Icons.check_box : Icons.check_box_outline_blank,
        size: 18, color: selected ? EngiColors.accentDark : EngiColors.muted);
      if (compact) {
        return IconButton(tooltip: label, onPressed: toggle, icon: icon,
          style: IconButton.styleFrom(backgroundColor: EngiColors.surface,
            minimumSize: const Size(36, 36), tapTargetSize: MaterialTapTargetSize.shrinkWrap));
      }
      return Semantics(selected: selected, child: Tooltip(message: label, child: TextButton.icon(
        onPressed: toggle, icon: icon,
        label: Text(selected ? 'Selected' : 'Compare', maxLines: 1),
        style: TextButton.styleFrom(
          foregroundColor: selected ? EngiColors.accentDark : EngiColors.muted,
          minimumSize: const Size(0, 32), padding: const EdgeInsets.symmetric(horizontal: 2),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      )));
    },
  );
}

class EngiComparisonBar extends StatelessWidget {
  const EngiComparisonBar({super.key, required this.store});
  final ComparisonStore store;
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store,
    builder: (context, _) {
      final items = store.items;
      if (items.isEmpty) return const SizedBox.shrink();
      return Material(
        color: Theme.of(context).colorScheme.surface,
        elevation: 6,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Compare components (${items.length}/4)',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    TextButton(onPressed: store.clear, child: const Text('Clear all')),
                    FilledButton(onPressed: items.length < 2 ? null : () =>
                      showDialog<void>(context: context, builder: (_) =>
                        EngiComparisonDialog(items: items)),
                      child: const Text('Compare now')),
                  ]),
                ]),
              SizedBox(height: 42, child: LayoutBuilder(builder: (context, area) =>
                SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
                  for (var i = 0; i < ComparisonStore.limit; i++)
                    Padding(padding: const EdgeInsets.only(right: 6),
                      child: SizedBox(width: ((area.maxWidth - 24) / 4).clamp(148.0, 280.0).toDouble(),
                        child: i < items.length
                          ? _SelectedSlot(item: items[i], onRemove: () => store.remove(items[i].key))
                          : const Center(child: Icon(Icons.add_circle_outline, color: EngiColors.muted)))),
                ])))),
            ]),
        ),
      );
    },
  );
}

class _SelectedSlot extends StatelessWidget {
  const _SelectedSlot({required this.item, required this.onRemove});
  final ComparisonSelection item;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) => Container(
    height: 40, decoration: BoxDecoration(
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(8)),
    child: Row(children: [
      const SizedBox(width: 4),
      SizedBox(width: 30, height: 30, child: _ProductThumb(url: item.imageUrl)),
      const SizedBox(width: 4),
      Expanded(child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodySmall)),
      IconButton(tooltip: 'Remove ${item.name} from comparison',
        onPressed: onRemove, icon: const Icon(Icons.close, size: 16),
        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
    ]),
  );
}

class _ProductThumb extends StatelessWidget {
  const _ProductThumb({this.url});
  final String? url;
  @override
  Widget build(BuildContext context) => ColoredBox(color: Colors.white,
    child: url == null || url!.isEmpty
      ? const Center(child: Icon(Icons.memory_outlined, color: EngiColors.muted))
      : Image.network(url!, fit: BoxFit.contain,
          webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
          errorBuilder: (_, _, _) => const Icon(Icons.memory_outlined)));
}

typedef ComparisonLoader = Future<Map<String, Map<String, dynamic>>> Function();

class EngiComparisonDialog extends StatefulWidget {
  const EngiComparisonDialog({super.key, required this.items,
    this.loader = loadComparisonProducts});
  final List<ComparisonSelection> items;
  final ComparisonLoader loader;
  @override
  State<EngiComparisonDialog> createState() => _EngiComparisonDialogState();
}
class _EngiComparisonDialogState extends State<EngiComparisonDialog> {
  late Future<Map<String, Map<String, dynamic>>> _products = widget.loader();
  final _horizontal = ScrollController();
  final _vertical = ScrollController();
  @override
  void dispose() {
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  String _price(Object? value) {
    final amount = double.tryParse('$value');
    if (amount == null || !amount.isFinite) return 'Price unavailable';
    return '₪${amount.toStringAsFixed(amount == amount.roundToDouble() ? 0 : 2)}';
  }

  String _value(Object? value) {
    if (value == null || value.toString().trim().isEmpty) return 'Not provided';
    return value.toString();
  }

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.all(16),
    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1050, maxHeight: 650),
      child: Padding(padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(child: Text('Compare components', style: Theme.of(context).textTheme.titleLarge)),
              IconButton(onPressed: () => Navigator.pop(context), tooltip: 'Close comparison',
                icon: const Icon(Icons.close)),
            ]),
            const SizedBox(height: 8),
            Expanded(child: FutureBuilder(future: _products, builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return Center(child: TextButton(onPressed: () =>
                  setState(() => _products = widget.loader()),
                  child: const Text('Could not load products. Retry')));
              }
              final rows = [for (final item in widget.items) snapshot.data![item.key]];
              final fields = <(String, String Function(Map<String, dynamic>))>[
                ('Price per item', (p) => _price(p['priceNis'])),
                ('Category', (p) => _value(p['categoryName'])),
                ('Source', (p) => p['isStudentListing'] == true ? 'Student listing' : 'Store product'),
                ('Seller / store', (p) => _value(p['supplierName'])),
                ('Condition', (p) => _value(p['itemCondition'])),
                ('Available quantity', (p) => _value(p['quantityAvailable'])),
                ('Description', (p) => _value(p['description'])),
              ];
              return LayoutBuilder(builder: (context, area) {
                final columnWidth = ((area.maxWidth - 132) / (rows.isEmpty ? 1 : rows.length))
                  .clamp(165.0, 310.0).toDouble();
                Widget cell(Widget child) => Padding(padding: const EdgeInsets.all(10), child: child);
                return Scrollbar(controller: _vertical, child: SingleChildScrollView(
                  controller: _vertical, primary: false,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Current marketplace data. Missing information is not inferred.'),
                    const SizedBox(height: 12),
                    Scrollbar(controller: _horizontal, thumbVisibility: true,
                      notificationPredicate: (n) => n.metrics.axis == Axis.horizontal,
                      child: SingleChildScrollView(controller: _horizontal,
                        scrollDirection: Axis.horizontal, primary: false,
                        child: Padding(padding: const EdgeInsets.only(bottom: 12),
                          child: Table(
                            defaultColumnWidth: FixedColumnWidth(columnWidth),
                            columnWidths: const {0: FixedColumnWidth(132)},
                            border: TableBorder.all(color: Theme.of(context).colorScheme.outlineVariant),
                            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                            children: [
                              TableRow(children: [
                                cell(const Text('Component', style: TextStyle(fontWeight: FontWeight.bold))),
                                for (final row in rows)
                                  cell(Column(mainAxisSize: MainAxisSize.min, children: [
                                    if (row != null) SizedBox(height: 90, width: 140,
                                      child: _ProductThumb(url: row['resolvedImageUrl'] as String?)),
                                    const SizedBox(height: 6),
                                    Text(row == null ? 'Product unavailable' : _value(row['name']),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontWeight: FontWeight.w700)),
                                  ])),
                              ]),
                              for (final field in fields)
                                TableRow(children: [
                                  cell(Text(field.$1, style: const TextStyle(fontWeight: FontWeight.w600))),
                                  for (final row in rows)
                                    cell(Text(row == null ? 'Unavailable' : field.$2(row))),
                                ]),
                            ],
                          ),
                        ),
                      )),
                    const SizedBox(height: 8),
                    const Text('Technical ratings require verified specifications. This table does not establish electrical compatibility.'),
                  ]),
                ));
              });
            })),
          ]),
      )),
  );
}
