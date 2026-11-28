import 'package:flutter/material.dart';

import '../design_tokens.dart';

/// Displays catalog data without inventing specifications or seller services.
class EngiProductDetails extends StatelessWidget {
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
    this.onContactSeller,
    this.onSellerProfile,
    this.condition,
    this.quantity,
    this.onSupplierLink,
    this.relatedCards = const [],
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
  final VoidCallback? onManageListing;
  final VoidCallback? onContactSeller;
  final VoidCallback? onSellerProfile;
  final String? condition;
  final String? quantity;
  final VoidCallback? onSupplierLink;
  final List<Widget> relatedCards;

  Widget _panel(Widget child) => Card(
    margin: EdgeInsets.zero,
    color: const Color(0xFFFFFBF3),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  TextStyle? _heading(BuildContext context, {bool large = false}) {
    final theme = Theme.of(context).textTheme;
    return (large ? theme.headlineMedium : theme.titleLarge)?.copyWith(
      fontFamily: 'EngiSerif',
      fontWeight: FontWeight.w700,
      color: EngiColors.primary,
    );
  }

  Widget _photo(double height, {required bool stretch}) {
    final picture = SizedBox(
      height: height,
      child: ColoredBox(
        color: Colors.white,
        child: Padding(padding: const EdgeInsets.all(18), child: image),
      ),
    );
    return _panel(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stretch) Expanded(child: picture) else picture,
        if (!hasImage)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('No product photo available', textAlign: TextAlign.center),
          ),
      ],
    ));
  }

  Widget _fact(BuildContext context, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(value, textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );

  Widget _summary(BuildContext context) => _panel(Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(category, style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: EngiColors.muted)),
        const SizedBox(height: 10),
        Text(name, style: _heading(context, large: true)),
        const SizedBox(height: 16),
        Text(price, style: Theme.of(context).textTheme.headlineMedium
          ?.copyWith(color: EngiColors.primary, fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),
        const Divider(height: 1, color: EngiColors.border),
        const SizedBox(height: 16),
        Row(children: [
          CircleAvatar(
            backgroundColor: EngiColors.surface,
            foregroundColor: EngiColors.primary,
            child: Icon(isStudentListing ? Icons.person_outline : Icons.storefront_outlined),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(isStudentListing ? 'Seller' : 'Supplier',
                style: Theme.of(context).textTheme.bodySmall),
              if (onSellerProfile != null)
                InkWell(onTap: onSellerProfile, child: Text(supplier, style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: EngiColors.accentDark, decoration: TextDecoration.underline, fontWeight: FontWeight.w700)))
              else Text(supplier.trim().isEmpty ? 'Not listed' : supplier,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            ],
          )),
        ]),
        const SizedBox(height: 16),
        if (isStudentListing) ...[
          _fact(context, 'Condition', condition ?? 'Not specified'),
          _fact(context, 'Available quantity', quantity ?? 'Not specified'),
          const SizedBox(height: 12),
          if (isOwnListing) ...[
            const Text('Your listing'),
            OutlinedButton(onPressed: onManageListing, child: const Text('Manage my listings')),
          ] else if (onContactSeller != null) ...[
            OutlinedButton.icon(onPressed: onContactSeller, icon: const Icon(Icons.chat_outlined),
              label: const Text('Contact via WhatsApp')),
            const Text('Available only if the seller chooses to share their number.'),
          ] else
            const Text('Direct contact with student sellers is not available yet.'),
        ] else ...[
          if (onSupplierLink != null)
            Align(alignment: Alignment.centerLeft, child: FilledButton.icon(
              onPressed: onSupplierLink,
              style: FilledButton.styleFrom(
                backgroundColor: EngiColors.accent,
                foregroundColor: EngiColors.accentInk,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
              ),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('View supplier product'),
            ))
          else
            const Text('Supplier product link unavailable.'),
          const SizedBox(height: 10),
          Text('Purchase directly from the supplier. EngiBridge lists this product for reference.',
            style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    ),
  ));

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, area) {
      final wide = area.maxWidth >= 740;
      final photo = _photo(wide ? 350 : 240, stretch: wide);
      final summary = _summary(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide)
            IntrinsicHeight(child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 5, child: photo),
                const SizedBox(width: 20),
                Expanded(flex: 6, child: summary),
              ],
            ))
          else ...[
            photo,
            const SizedBox(height: 16),
            summary,
          ],
          const SizedBox(height: 20),
          _panel(Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Product description', style: _heading(context)),
                const SizedBox(height: 12),
                Text(description.trim().isEmpty
                  ? 'Description not available yet.' : description,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5)),
                if (!isStudentListing) ...[
                  const SizedBox(height: 16),
                  Text('Engineering specifications are pending verification.',
                    style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          )),
          if (relatedCards.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Related components', style: _heading(context)),
            const SizedBox(height: 12),
            LayoutBuilder(builder: (context, space) {
              final columns = space.maxWidth >= 1000 ? 3
                  : space.maxWidth >= 680 ? 2 : 1;
              final width = (space.maxWidth - (columns - 1) * 14) / columns;
              return Wrap(spacing: 14, runSpacing: 14, children: [
                for (final card in relatedCards)
                  SizedBox(width: width, child: card),
              ]);
            }),
          ],
        ],
      );
    },
  );
}
