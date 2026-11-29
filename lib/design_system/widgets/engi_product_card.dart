import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'engi_hover.dart';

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
    this.horizontal = false,
    this.marketplace = false,
  });

  final String name;
  final String category;
  final String supplier;
  final Object? price;
  final String? imageUrl;
  final VoidCallback onDetails;
  final bool reserveTitleSpace;
  final bool horizontal;
  final bool marketplace;

  static int previewColumns(double width) => width >= 1050 ? 4 : width >= 900 ? 3 : width >= 620 ? 2 : 1;

  static double previewHeight(BuildContext context, double width) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return (width < 214 ? 340.0 : 286.0) + (scale > 1 ? (scale - 1) * 180 : 0);
  }

  static String formatPrice(Object? value) {
    final amount = double.tryParse('$value');
    if (amount == null || !amount.isFinite) return 'Price unavailable';
    return '₪${amount.toStringAsFixed(amount == amount.roundToDouble() ? 0 : 2)}';
  }

  Widget _placeholder() => const Center(
    child: Icon(Icons.memory_outlined, color: EngiColors.muted, size: 40),
  );

  Widget _titleAndSupplier(BuildContext context) {
    final theme = Theme.of(context);
    final titleStyle = theme.textTheme.titleSmall!
        .copyWith(fontWeight: FontWeight.w700);
    final supplierStyle = theme.textTheme.bodySmall!
        .copyWith(color: theme.colorScheme.onSurfaceVariant);
    final title = Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
      style: titleStyle);
    final seller = Text(supplier.isEmpty ? 'Supplier not listed' : supplier,
      maxLines: 1, overflow: TextOverflow.ellipsis, style: supplierStyle);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [title, SizedBox(height: reserveTitleSpace ? 2 : 4), seller],
    );
    if (!reserveTitleSpace) return content;

    double textHeight(String sample, TextStyle style, int lines) {
      final painter = TextPainter(
        text: TextSpan(text: sample, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: lines,
      )..layout();
      final height = painter.height;
      painter.dispose();
      return height;
    }

    // Keep the supplier adjacent to the title. Reserve any extra line below
    // the pair instead, so all Home cards align without a gap between labels.
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: textHeight('Ag\nAg', titleStyle, 2) +
            2 + textHeight('Ag', supplierStyle, 1),
      ),
      child: content,
    );
  }

  Widget _horizontalCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: marketplace ? const Color(0xFFFFFBF3) : null,
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(builder: (context, constraints) {
        final imageWidth = constraints.maxWidth < 300 ? 86.0 : 108.0;
        return Stack(
          children: [
            Positioned(
              left: 0, top: 0, bottom: 0, width: imageWidth,
              child: const ColoredBox(
                key: ValueKey('horizontal-product-image-background'),
                color: Colors.white,
              ),
            ),
            Row(
              children: [
                SizedBox(
                  width: imageWidth,
                  height: imageWidth,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: imageUrl == null || imageUrl!.isEmpty
                        ? _placeholder()
                        : Image.network(imageUrl!, fit: BoxFit.contain,
                            webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                            errorBuilder: (_, _, _) => _placeholder()),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(category, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall),
                        const SizedBox(height: 3),
                        Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700)),
                        Text(supplier.isEmpty ? 'Supplier not listed' : supplier,
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall),
                        const SizedBox(height: 6),
                        LayoutBuilder(builder: (context, area) {
                          final amount = Text(formatPrice(price),
                            maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w700));
                          final button = FilledButton(
                            onPressed: onDetails,
                            style: FilledButton.styleFrom(
                              backgroundColor: EngiColors.accent,
                              foregroundColor: EngiColors.accentInk,
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(horizontal: 12)),
                            child: const Text('Details'),
                          );
                          if (area.maxWidth < 155 ||
                              MediaQuery.textScalerOf(context).scale(14) > 20) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                amount,
                                const SizedBox(height: 4),
                                Align(alignment: Alignment.centerRight, child: button),
                              ],
                            );
                          }
                          return Row(children: [
                            Expanded(child: amount),
                            const SizedBox(width: 8),
                            EngiHover(scale: 1.04, child: button),
                          ]);
                        }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      }),
    );
  }

  Widget _marketplaceHorizontal(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: const Color(0xFFFFF6E5),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(builder: (context, area) {
        final photoWidth = (area.maxWidth * .38)
          .clamp(86.0, 160.0).toDouble();
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final inline = area.maxWidth - photoWidth - 20 >= 175 && scale <= 1.2;
        final height = (inline ? 152.0 : 190.0) +
          (scale > 1 ? (scale - 1) * 180 : 0);
        final amount = Text(formatPrice(price), maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            color: EngiColors.primary, fontWeight: FontWeight.w700));
        final button = FilledButton(
          onPressed: onDetails,
          style: FilledButton.styleFrom(
            backgroundColor: EngiColors.accent,
            foregroundColor: EngiColors.accentInk,
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 10)),
          child: const Text('Details', maxLines: 1));
        return SizedBox(height: height, child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: photoWidth, child: ColoredBox(
              color: Colors.white,
              child: Padding(padding: const EdgeInsets.all(5),
                child: imageUrl == null || imageUrl!.isEmpty ? _placeholder()
                  : Image.network(imageUrl!, fit: BoxFit.contain,
                      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                      errorBuilder: (_, _, _) => _placeholder())))),
            Expanded(child: Padding(padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(category, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(color: EngiColors.muted)),
                const SizedBox(height: 5),
                Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(supplier.isEmpty ? 'Supplier not listed' : supplier,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall),
                const Spacer(),
                if (inline)
                  Row(children: [Expanded(child: amount),
                    const SizedBox(width: 6), EngiHover(scale: 1.04, child: button)])
                else ...[
                  amount,
                  const SizedBox(height: 4),
                  Align(alignment: Alignment.centerRight, child: button),
                ],
              ]))),
          ],
        ));
      }),
    );
  }

  @override
  Widget build(BuildContext context) => EngiHover(
    scale: 1.015, lift: .012, shadow: true,
    child: Material(type: MaterialType.transparency,
      child: InkWell(onTap: onDetails, borderRadius: BorderRadius.circular(10),
        mouseCursor: SystemMouseCursors.click, child: _buildCard(context))),
  );

  Widget _buildCard(BuildContext context) {
    if (horizontal && marketplace) return _marketplaceHorizontal(context);
    if (horizontal) return _horizontalCard(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      color: marketplace ? const Color(0xFFFFFBF3) : null,
      margin: marketplace ? EdgeInsets.zero : null,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ColoredBox(
              color: Colors.white,
              child: Padding(
                padding: EdgeInsets.all(marketplace ? 10 : reserveTitleSpace ? 2 : 12),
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
            padding: EdgeInsets.all(marketplace ? 12 : reserveTitleSpace ? 9 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(category, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant)),
                const SizedBox(height: 5),
                _titleAndSupplier(context),
                if (marketplace)
                  const SizedBox(height: 4)
                else
                  Divider(height: reserveTitleSpace ? 12 : 18),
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
                      children: [amount, const SizedBox(height: 4), EngiHover(scale: 1.04, child: button)],
                    );
                  }
                  return Row(children: [
                    Expanded(child: amount),
                    const SizedBox(width: 8),
                    EngiHover(scale: 1.04, child: button),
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
