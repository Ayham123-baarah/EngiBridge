import 'package:flutter/material.dart';
import 'engi_product_card.dart';
import 'listing_photo_gallery.dart';

/// Preview real catalog data without leaving the current browsing position.
Future<void> showEngiQuickView(BuildContext context, {
  required String name, required String category, required String supplier,
  required Object? price, required List<String> images, required String description,
  required VoidCallback onDetails, String? condition,
}) => showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
  title: Text(name),
  content: SizedBox(width: 520, child: SingleChildScrollView(
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(height: 225, width: double.infinity, child: ColoredBox(
        color: Colors.white,
        child: images.isEmpty
          ? const Center(child: Icon(Icons.memory_outlined, size: 48))
          : ListingPhotoGallery(urls: images),
      )),
      const SizedBox(height: 14),
      Text(category, style: Theme.of(dialogContext).textTheme.bodySmall),
      Text(supplier),
      if (condition != null && condition.isNotEmpty) Text('Condition: $condition'),
      const SizedBox(height: 8),
      Text(EngiProductCard.formatPrice(price),
        style: Theme.of(dialogContext).textTheme.titleLarge),
      if (description.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(description, maxLines: 5, overflow: TextOverflow.ellipsis),
      ],
    ]),
  )),
  actions: [
    TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
    FilledButton(onPressed: () {
      Navigator.pop(dialogContext);
      onDetails();
    }, child: const Text('View full details')),
  ],
));
