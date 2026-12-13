import '../../l10n/engi_localization.dart';
import '../../services/favorites_store.dart';
import 'favorite_button.dart';
import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'engi_hover.dart';
import 'engi_browse_layout.dart';
import 'profile_identity_header.dart';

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
    this.alignSeller = false,
    this.horizontal = false,
    this.marketplace = false,
    this.isStudentListing,
    this.condition,
    this.onSeller,
    this.sellerAvatarUrl,
    this.onQuickView,
    this.favorites,
    this.favoriteKey,
  });

  final String name;
  final String category;
  final String supplier;
  final Object? price;
  final String? imageUrl;
  final VoidCallback onDetails;
  final bool reserveTitleSpace;
  final bool alignSeller;
  final bool horizontal;
  final bool marketplace;
  final bool? isStudentListing;
  final String? condition;
  final VoidCallback? onSeller;
  final String? sellerAvatarUrl;
  final VoidCallback? onQuickView;
  final FavoritesStore? favorites;
  final String? favoriteKey;
  bool get _hasFavorite => favorites != null && favoriteKey != null;

  static int previewColumns(double width) => width >= 1050 ? 4 : width >= 900 ? 3 : width >= 620 ? 2 : 1;

  static double previewHeight(BuildContext context, double width) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return (width < 214 ? 340.0 : 286.0) + (scale > 1 ? (scale - 1) * 180 : 0);
  }

  static double marketplaceHeight(BuildContext context, double width) =>
    EngiBrowseMetrics.cardHeight(context, width);

  static String formatPrice(Object? value) {
    final amount = double.tryParse('$value');
    if (amount == null || !amount.isFinite) return 'Price unavailable';
    return '₪${amount.toStringAsFixed(amount == amount.roundToDouble() ? 0 : 2)}';
  }

  Widget _placeholder() => const Center(
    child: Icon(Icons.memory_outlined, color: EngiColors.muted, size: 40),
  );

  /// API-owned photos support CORS and Flutter image caching. Keep HTML for
  /// external suppliers whose servers do not provide CORS headers.
  static WebHtmlElementStrategy imageStrategy(String url) {
    final uri = Uri.tryParse(url);
    final api = Uri.tryParse(const String.fromEnvironment('API_BASE_URL',
      defaultValue: 'http://localhost:3000'));
    if (uri != null && api != null && uri.hasAuthority && api.hasAuthority &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        (api.scheme == 'http' || api.scheme == 'https') && uri.origin == api.origin &&
        (uri.path.startsWith('/media/catalog/') ||
          (uri.path.startsWith('/marketplace/') && uri.path.contains('/images/')))) {
      return WebHtmlElementStrategy.fallback;
    }
    return WebHtmlElementStrategy.prefer;
  }

  Widget _photo() {
    if (imageUrl == null || imageUrl!.isEmpty) return _placeholder();
    return ClipRect(child: Image.network(
      imageUrl!, fit: BoxFit.contain,
      webHtmlElementStrategy: imageStrategy(imageUrl!),
      errorBuilder: (_, _, _) => _placeholder(),
    ));
  }

  Widget _sourceLabel(BuildContext context) {
    final student = isStudentListing == true;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: student ? Theme.of(context).colorScheme.secondaryContainer : Theme.of(context).colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: EngiText(student ? 'Student listing' : 'Store product',
          maxLines: 1, overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: student ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _seller(BuildContext context, TextStyle? style) {
    final name = supplier.isEmpty ? context.tr('Supplier not listed') : supplier;
    final label = condition?.trim();
    final text = Text(
      label == null || label.isEmpty ? name : '$name · ${context.tr(label)}',
      maxLines: 1, overflow: TextOverflow.ellipsis,
      style: onSeller == null ? style : style?.copyWith(
        color: Theme.of(context).colorScheme.secondary, decoration: TextDecoration.underline),
    );
    final content = isStudentListing == true
      ? Row(mainAxisSize: MainAxisSize.min, children: [
          ProfileAvatar(name: name, url: sellerAvatarUrl, radius: 9),
          const SizedBox(width: 5), Flexible(child: text),
        ])
      : text;
    if (onSeller == null) return content;
    return InkWell(
      onTap: onSeller, mouseCursor: SystemMouseCursors.click,
      child: Semantics(link: true, child: content),
    );
  }

  Widget _titleAndSupplier(BuildContext context) {
    final theme = Theme.of(context);
    final titleStyle = theme.textTheme.titleSmall!
        .copyWith(fontWeight: FontWeight.w700);
    final supplierStyle = theme.textTheme.bodySmall!
        .copyWith(color: theme.colorScheme.onSurfaceVariant);
    final title = Tooltip(message: name, child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
      style: titleStyle));
    final seller = _seller(context, supplierStyle);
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

    if (alignSeller) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        SizedBox(height: textHeight('Ag\nAg', titleStyle, 2).ceilToDouble() + 1,
          child: Align(alignment: AlignmentDirectional.topStart, child: title)),
        const SizedBox(height: 2),
        SizedBox(height: textHeight('Ag', supplierStyle, 1).clamp(18.0, double.infinity).ceilToDouble() + 1,
          child: Align(alignment: AlignmentDirectional.centerStart, child: seller)),
      ]);
    }

    // Keep the supplier adjacent to the title. Reserve any extra line below
    // the pair instead, so all Home cards align without a gap between labels.
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: textHeight('Ag\nAg', titleStyle, 2) +
            2 + (isStudentListing == true
              ? textHeight('Ag', supplierStyle, 1).clamp(18.0, double.infinity).toDouble()
              : textHeight('Ag', supplierStyle, 1)),
      ),
      child: content,
    );
  }

  Widget _horizontalCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: marketplace && theme.brightness == Brightness.light ? theme.colorScheme.surface : null,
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
                    child: _photo(),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        EngiText(category, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall),
                        const SizedBox(height: 3),
                        Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700)),
                        _seller(context, theme.textTheme.bodySmall),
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
                              backgroundColor: theme.colorScheme.primaryContainer,
                              foregroundColor: theme.colorScheme.onPrimaryContainer,
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.symmetric(horizontal: 12)),
                            child: const EngiText('Details'),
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
                            EngiHover(scale: 1.04, scrollAware: true, child: button),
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
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outlineVariant)),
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
            color: theme.colorScheme.primary, fontWeight: FontWeight.w700));
        final button = FilledButton(
          onPressed: onDetails,
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.primaryContainer,
            foregroundColor: theme.colorScheme.onPrimaryContainer,
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 10)),
          child: const EngiText('Details', maxLines: 1));
        return SizedBox(height: height, child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: photoWidth, child: ColoredBox(
              color: Colors.white,
              child: Stack(fit: StackFit.expand, children: [
                Padding(padding: const EdgeInsets.all(5), child: _photo()),
                if (_hasFavorite) Positioned(top: 2, right: 2, child: FavoriteButton(store: favorites!, productKey: favoriteKey!)),
                if (onQuickView != null) Positioned(top: 2, left: 2, child: IconButton(
                  tooltip: context.tr('Quick view'), onPressed: onQuickView,
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  style: IconButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.surface,
                    foregroundColor: Theme.of(context).brightness == Brightness.dark
                        ? EngiColors.darkAction : EngiColors.actionText,
                    minimumSize: const Size(36, 36), tapTargetSize: MaterialTapTargetSize.shrinkWrap))),
              ]))),
            Expanded(child: Padding(padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(isStudentListing == null ? category :
                  '${isStudentListing == true ? 'Student listing' : 'Store product'} · $category',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 5),
                Text(name, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                _seller(context, theme.textTheme.bodySmall),
                const Spacer(),
                if (inline)
                  Row(children: [Expanded(child: amount),
                    const SizedBox(width: 6), EngiHover(scale: 1.04, scrollAware: true, child: button)])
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

  /// Editorial product cards share the project gallery's framed media,
  /// typography and separated footer without cropping technical photos.
  Widget _marketplaceCard(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final amount = Text(formatPrice(price), maxLines: 1, overflow: TextOverflow.ellipsis,
      style: theme.textTheme.titleLarge?.copyWith(color: scheme.primary, fontWeight: FontWeight.w800, letterSpacing: -.4));
    final action = EngiBrowseCard.details(onDetails, showArrow: false);
    return EngiBrowseCard(
      cardKey: const ValueKey('marketplace-editorial-card'), onTap: onDetails,
      media: ColoredBox(color: Colors.white, child: Stack(fit: StackFit.expand, children: [
        Padding(padding: EdgeInsets.fromLTRB(alignSeller ? 1 : 3,
          isStudentListing != null || onQuickView != null || _hasFavorite ? (alignSeller ? 28 : 32) : 4,
          alignSeller ? 1 : 3, alignSeller ? 1 : 3),
          child: _photo()),
        if (isStudentListing != null)
          PositionedDirectional(start: 7, top: 8, end: (onQuickView == null ? 7 : 43) + (_hasFavorite ? 40 : 0),
            child: Align(alignment: AlignmentDirectional.centerStart, child: _sourceLabel(context))),
        if (_hasFavorite)
          PositionedDirectional(end: 2, top: 2, child: FavoriteButton(store: favorites!, productKey: favoriteKey!)),
        if (onQuickView != null)
          PositionedDirectional(end: _hasFavorite ? 44 : 2, top: 2, child: IconButton(
            tooltip: context.tr('Quick view'), onPressed: onQuickView,
            icon: const Icon(Icons.visibility_outlined, size: 18),
            style: IconButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.surface,
              foregroundColor: Theme.of(context).brightness == Brightness.dark
                        ? EngiColors.darkAction : EngiColors.actionText, minimumSize: const Size(36, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap))),
      ])),
      body: Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start, children: [
        EngiText(category, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: EngiBrowseCard.categoryStyle(context)),
        const SizedBox(height: 5),
        _titleAndSupplier(context),
      ]),
      footer: LayoutBuilder(builder: (context, area) {
        if (area.maxWidth < 165 || MediaQuery.textScalerOf(context).scale(14) > 20) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            amount, Align(alignment: Alignment.centerRight, child: action),
          ]);
        }
        return Row(children: [Expanded(child: amount), const SizedBox(width: 6), action]);
      }),
    );
  }

  @override
  Widget build(BuildContext context) => marketplace && !horizontal ? _marketplaceCard(context) : EngiHover(
    scale: 1.015, lift: .012, shadow: true, scrollAware: true,
    child: Material(type: MaterialType.transparency,
      child: InkWell(onTap: onDetails, borderRadius: BorderRadius.circular(10),
        mouseCursor: SystemMouseCursors.click, child: _buildCard(context))),
  );

  Widget _buildCard(BuildContext context) {
    if (horizontal && marketplace) return _marketplaceHorizontal(context);
    if (horizontal) return _horizontalCard(context);
    if (marketplace) return _marketplaceCard(context);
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
              child: Stack(fit: StackFit.expand, children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(3, isStudentListing == null ? 3 : 24, 3, 3),
                  child: _photo(),
                ),
                if (isStudentListing != null)
                  PositionedDirectional(start: 8, top: 7, end: (onQuickView == null ? 8 : 46) + (_hasFavorite ? 44 : 0),
                    child: Align(alignment: AlignmentDirectional.centerStart,
                      child: _sourceLabel(context))),
                if (_hasFavorite)
                  PositionedDirectional(end: 3, top: 2, child: FavoriteButton(store: favorites!, productKey: favoriteKey!)),
                if (onQuickView != null)
                  PositionedDirectional(end: _hasFavorite ? 47 : 3, top: 2, child: IconButton(
                    tooltip: context.tr('Quick view'), onPressed: onQuickView,
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    style: IconButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.surface,
                      foregroundColor: Theme.of(context).brightness == Brightness.dark
                        ? EngiColors.darkAction : EngiColors.actionText,
                      minimumSize: const Size(36, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  )),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                EngiText(category, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant)),
                const SizedBox(height: 3),
                _titleAndSupplier(context),
                const SizedBox(height: 5),
                LayoutBuilder(builder: (context, size) {
                  final amount = Text(formatPrice(price),
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.primary, fontWeight: FontWeight.w700),
                    maxLines: 2, overflow: TextOverflow.ellipsis);
                  final button = FilledButton(
                    onPressed: onDetails,
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.primaryContainer,
                      foregroundColor: theme.colorScheme.onPrimaryContainer,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: const EngiText('Details'),
                  );
                  if (size.maxWidth < 200 || MediaQuery.textScalerOf(context).scale(14) > 20) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [amount, const SizedBox(height: 4), EngiHover(scale: 1.04, scrollAware: true, child: button)],
                    );
                  }
                  return Row(children: [
                    Expanded(child: amount),
                    const SizedBox(width: 8),
                    EngiHover(scale: 1.04, scrollAware: true, child: button),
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
