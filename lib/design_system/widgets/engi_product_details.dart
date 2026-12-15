import '../../l10n/engi_localization.dart';
import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'engi_browse_layout.dart';
import 'engi_details_layout.dart';
import 'profile_identity_header.dart';

/// Displays catalog data without inventing specifications or seller services.
class EngiProductDetails extends StatefulWidget {
  const EngiProductDetails({
    super.key,
    required this.name,
    required this.category,
    required this.price,
    required this.description,
    required this.supplier,
    required this.image,
    required this.hasImage,
    required this.isStudentListing,
    this.isOwnListing = false,
    this.onManageListing,
    this.onReportListing,
    this.onBuy,
    this.onContactSeller,
    this.onMessageSeller,
    this.messageBusy = false,
    this.contactAvailable,
    this.showCategory = true,
    this.onSellerProfile,
    this.sellerAvatarUrl,
    this.condition,
    this.quantity,
    this.onSupplierLink,
    this.relatedCards = const [],
    this.recentCards = const [],
    this.favorite,
    this.specifications = const [],
    this.onDatasheet,
  });

  final String name;
  final String category;
  final String price;
  final String description;
  final String supplier;
  final Widget image;
  final bool hasImage;
  final bool isStudentListing;
  final bool isOwnListing;
  final VoidCallback? onManageListing, onReportListing, onBuy;
  final VoidCallback? onContactSeller, onMessageSeller;
  final bool messageBusy, showCategory;
  final Future<bool>? contactAvailable;
  final VoidCallback? onSellerProfile;
  final String? sellerAvatarUrl;
  final String? condition;
  final String? quantity;
  final VoidCallback? onSupplierLink;
  final List<Widget> relatedCards, recentCards;
  final Widget? favorite;
  final List<String> specifications;
  final VoidCallback? onDatasheet;

  @override
  State<EngiProductDetails> createState() => _EngiProductDetailsState();
}

class _EngiProductDetailsState extends State<EngiProductDetails> {
  Widget _panel(Widget child) => EngiDetailsPanel(child: child);

  TextStyle? _heading(BuildContext context, {bool large = false}) {
    final theme = Theme.of(context).textTheme;
    return (large ? theme.headlineMedium : theme.titleLarge)?.copyWith(
      fontFamily: 'EngiSerif',
      fontWeight: FontWeight.w700,
      fontSize: large ? 32 : null,
      color: Theme.of(context).colorScheme.primary,
    );
  }

  Widget _photo(double height, {required bool stretch}) {
    final picture = SizedBox(
      height: height,
      child: ColoredBox(
        color: Colors.white,
        child: Padding(padding: const EdgeInsets.all(12), child: widget.image),
      ),
    );
    return _panel(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stretch) Expanded(child: picture) else picture,
        if (!widget.hasImage)
          const Padding(
            padding: EdgeInsets.all(12),
            child: EngiText('No product photo available', textAlign: TextAlign.center),
          ),
      ],
    ));
  }

  Widget _fact(BuildContext context, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: EngiText(label, style: Theme.of(context).textTheme.bodySmall)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(value, textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );

  Widget _summaryFact(BuildContext context, String label, String value) => DecoratedBox(
    decoration: BoxDecoration(border: Border.all(color: EngiColors.border),
      borderRadius: BorderRadius.circular(8)),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        EngiText(label, style: Theme.of(context).textTheme.labelSmall),
        const SizedBox(height: 3),
        EngiText(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ])),
  );

  ButtonStyle _primaryAction() => FilledButton.styleFrom(
    backgroundColor: EngiColors.accent, foregroundColor: EngiColors.accentInk,
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
  );

  Widget _summary(BuildContext context) => _panel(Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Align(alignment: AlignmentDirectional.centerStart,
            child: DecoratedBox(decoration: BoxDecoration(
              color: widget.isStudentListing ? EngiColors.accent.withValues(alpha: .12) : Theme.of(context).colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(6)), child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                child: EngiText(widget.isStudentListing ? 'Student listing' : 'Store product',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Theme.of(context).colorScheme.secondary)))))),
          const SizedBox(width: 8),
          ?widget.favorite,
        ]),
        const SizedBox(height: 12),
        if (widget.showCategory) ...[
          Text(widget.category.split(' / ').map(context.tr).join(' / '), style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 6),
        ],
        Text(widget.name, style: _heading(context, large: true)),
        const SizedBox(height: 10),
        Text(widget.price, style: Theme.of(context).textTheme.headlineMedium
          ?.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w800, fontSize: 34)),
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 16),
        if (widget.isStudentListing) ...[
          Wrap(spacing: 8, runSpacing: 8, children: [
            _summaryFact(context, 'Condition', widget.condition ?? 'Not specified'),
            _summaryFact(context, 'Available quantity', widget.quantity ?? 'Not specified'),
          ]),
          const SizedBox(height: 14),
        ],
        Material(color: Theme.of(context).colorScheme.surfaceContainerHigh.withValues(alpha: .65),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(borderRadius: BorderRadius.circular(10), onTap: widget.onSellerProfile,
            child: Padding(padding: const EdgeInsets.all(10), child: Row(children: [
              if (widget.isStudentListing)
                ProfileAvatar(name: widget.supplier, url: widget.sellerAvatarUrl, radius: 21)
              else CircleAvatar(backgroundColor: Theme.of(context).colorScheme.surfaceContainerHigh,
                foregroundColor: Theme.of(context).colorScheme.primary, child: const Icon(Icons.storefront_outlined)),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                EngiText(widget.isStudentListing ? 'Seller' : 'Supplier', style: Theme.of(context).textTheme.bodySmall),
                Text(widget.supplier.trim().isEmpty ? context.tr('Not listed') : widget.supplier,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                if (widget.onSellerProfile != null)
                  EngiText('View profile', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.secondary)),
              ])),
              if (widget.onSellerProfile != null) const Icon(Icons.chevron_right),
            ])))),
        const SizedBox(height: 14),
        if (widget.isStudentListing) ...[
          if (widget.isOwnListing) ...[
            EngiText('Your listing', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            FilledButton(onPressed: widget.onManageListing, style: _primaryAction(), child: const EngiText('Manage my listings')),
          ] else ...[
            if (widget.onBuy != null) ...[
              FilledButton.icon(onPressed: widget.onBuy, style: _primaryAction(),
                icon: const Icon(Icons.shopping_bag_outlined), label: const EngiText('Buy now')),
              const SizedBox(height: 8),
            ],
            if (widget.onMessageSeller != null)
              FilledButton.icon(
                onPressed: widget.messageBusy ? null : widget.onMessageSeller,
                style: widget.onBuy == null ? _primaryAction() : FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
                  foregroundColor: Theme.of(context).colorScheme.onSecondaryContainer,
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12)),
                icon: widget.messageBusy ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.chat_bubble_outline, size: 19),
                label: EngiText(widget.messageBusy ? 'Opening conversation…' : 'Message seller'),
              ),
            if (widget.onContactSeller != null)
              FutureBuilder<bool>(future: widget.contactAvailable, builder: (context, snapshot) {
                if (widget.contactAvailable != null && snapshot.data != true) return const SizedBox.shrink();
                return Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton.icon(
                  onPressed: widget.onContactSeller, icon: const Icon(Icons.chat_outlined, size: 18),
                  label: const EngiText('Contact via WhatsApp')));
              }),
            if (widget.onMessageSeller == null && widget.onContactSeller == null)
              const EngiText('Contact details unavailable.'),
            if (widget.onReportListing != null)
              Align(alignment:AlignmentDirectional.centerStart,child:TextButton.icon(
                onPressed:widget.onReportListing,icon:const Icon(Icons.flag_outlined,size:18),
                label:Text(context.isArabic ? 'الإبلاغ عن الإعلان' : 'Report listing'))),
          ],
        ] else ...[
          if (widget.onSupplierLink != null)
            FilledButton.icon(
              onPressed: widget.onSupplierLink,
              style: FilledButton.styleFrom(
                backgroundColor: EngiColors.accent,
                foregroundColor: EngiColors.accentInk,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
              ),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const EngiText('View supplier product'),
            )
          else
            const EngiText('Supplier product link unavailable.'),
          const SizedBox(height: 10),
          EngiText('Purchase directly from the supplier. EngiBridge lists this product for reference.',
            style: Theme.of(context).textTheme.bodySmall),
        ],
        if (widget.onDatasheet != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: widget.onDatasheet,
            icon: const Icon(Icons.description_outlined), label: const EngiText('Open datasheet')),
        ],
      ],
    ),
  ));

  // Vertical product cards contain Expanded and require a finite height.
  // Both sections share the same sizing contract as the marketplace grid.
  Widget _productCards(List<Widget> cards) => LayoutBuilder(
    builder: (context, space) {
      final width = EngiMarketplaceMetrics.cardWidth(space.maxWidth);
      final height = EngiMarketplaceMetrics.cardHeight(context, width);
      return Wrap(spacing: 14, runSpacing: 14, children: [
        for (final card in cards)
          SizedBox(width: width, height: height, child: card),
      ]);
    },
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, area) {
      final wide = area.maxWidth >= 740;
      final photo = _photo(wide ? 330 : 280, stretch: wide);
      final summary = _summary(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(constraints: BoxConstraints(minHeight: wide ? 340 : 0),
            child: EngiDetailsPair(left: photo, right: summary, wide: wide, equalHeight: wide)),
          const SizedBox(height: 20),
          _panel(Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              EngiText('Product description', style: _heading(context)),
              const SizedBox(height: 10),
              Text(widget.description.trim().isEmpty ? context.tr('Description not available yet.') : widget.description,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5)),
              const SizedBox(height: 18),
              const Divider(height: 1),
              const SizedBox(height: 16),
              EngiText('Technical specifications', style: _heading(context)),
              if (widget.isStudentListing && widget.specifications.any((row) => row.trim().isNotEmpty))
                EngiText('Specifications provided by the seller.', style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 10),
              if (widget.specifications.where((row) => row.trim().isNotEmpty).isEmpty)
                const EngiText('No verified technical specifications available.'),
              for (final row in widget.specifications.where((row) => row.trim().isNotEmpty))
                if (row.indexOf(':') > 0)
                  _fact(context, row.substring(0, row.indexOf(':')).trim(), row.substring(row.indexOf(':') + 1).trim())
                else Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(row)),
            ]),
          )),
          if (widget.relatedCards.isNotEmpty) ...[
            const SizedBox(height: 24),
            EngiText('Related components', style: _heading(context)),
            const SizedBox(height: 12),
            _productCards(widget.relatedCards),
          ],
          if (widget.recentCards.isNotEmpty) ...[
            const SizedBox(height: 24),
            EngiText('Recently viewed', style: _heading(context)),
            const SizedBox(height: 12),
            _productCards(widget.recentCards),
          ],
        ],
      );
    },
  );
}
