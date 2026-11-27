import 'package:flutter/material.dart';

import '../design_tokens.dart';

/// Shared product presentation. The parent owns data and navigation.
class EngiProductCard extends StatelessWidget {
  const EngiProductCard({
    super.key,
    required this.name,
    required this.category,
    required this.supplier,
    required this.price,
    required this.imageUrl,
    required this.onDetails,
    this.reserveTitleSpace = false,
  });

  final String name;
  final String category;
  final String supplier;
  final Object? price;
  final String? imageUrl;
  final VoidCallback onDetails;
  final bool reserveTitleSpace;

  static String formatPrice(Object? value) {
    final amount = double.tryParse('$value');
    if (amount == null || !amount.isFinite) return 'Price unavailable';
    return '₪${amount.toStringAsFixed(amount == amount.roundToDouble() ? 0 : 2)}';
  }

  Widget _placeholder() => const Center(
    child: Icon(Icons.memory_outlined, color: EngiColors.muted, size: 40),
  );

  Widget _twoLineTitle(BuildContext context) {
    final style = Theme.of(context).textTheme.titleSmall!
        .copyWith(fontWeight: FontWeight.w700);
    final painter = TextPainter(
      text: TextSpan(text: 'Ag\nAg', style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 2,
    )..layout();
    final height = painter.height;
    painter.dispose();
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
        style: style),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ColoredBox(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: imageUrl == null || imageUrl!.isEmpty
                    ? _placeholder()
                    : Image.network(
                        imageUrl!,
                        fit: BoxFit.contain,
                        webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                        errorBuilder: (_, _, _) => _placeholder(),
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(category, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant)),
                const SizedBox(height: 5),
                if (reserveTitleSpace)
                  _twoLineTitle(context)
                else
                  Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(supplier.isEmpty ? 'Supplier not listed' : supplier,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant)),
                const Divider(height: 18),
                LayoutBuilder(builder: (context, size) {
                  final amount = Text(formatPrice(price),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: scheme.primary, fontWeight: FontWeight.w700),
                    maxLines: 2, overflow: TextOverflow.ellipsis);
                  final button = FilledButton(
                    onPressed: onDetails,
                    style: FilledButton.styleFrom(
                      backgroundColor: EngiColors.accent,
                      foregroundColor: EngiColors.accentInk,
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: const Text('Details'),
                  );
                  if (size.maxWidth < 190) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [amount, const SizedBox(height: 4), button],
                    );
                  }
                  return Row(children: [
                    Expanded(child: amount),
                    const SizedBox(width: 8),
                    button,
                  ]);
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
