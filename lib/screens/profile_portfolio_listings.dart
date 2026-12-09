import 'package:flutter/material.dart';
import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_browse_layout.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../models/profile_identity.dart';
import '../services/auth_session.dart';

class ProfilePortfolioStats extends StatelessWidget {
  const ProfilePortfolioStats({super.key, required this.projectCount, required this.listingCount});
  final int? projectCount;
  final int listingCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget metric(IconData icon, String label, int? count) => Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 22, color: EngiColors.accentDark),
        const SizedBox(height: 6),
        Text(count?.toString() ?? '—', style: theme.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700, color: EngiColors.primary)),
        Text(label, style: theme.textTheme.bodySmall),
      ]);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EngiColors.accent.withValues(alpha: .06),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(EngiRadius.lg)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: metric(Icons.folder_outlined, 'Published projects', projectCount)),
        const SizedBox(width: 12),
        Expanded(child: metric(Icons.storefront_outlined, 'Available listings', listingCount)),
      ]),
    );
  }
}

class ProfilePortfolioListings extends StatelessWidget {
  const ProfilePortfolioListings({super.key, required this.profile, required this.onOpen});
  final ProfileIdentity profile;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = profile.listings;
    final api = AuthApi();
    final photos = {for (final item in items) item['id']:
      api.resolveListingImage((item['imageUrls'] as List?)?.firstOrNull)};
    api.close();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Published listings (${items.length})', style: theme.textTheme.headlineSmall?.copyWith(
        fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: EngiColors.primary)),
      const SizedBox(height: 4),
      Text('Browse components currently offered by this member.',
        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      const SizedBox(height: 16),
      if (items.isEmpty)
        Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(
          color: theme.colorScheme.surface, border: Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(EngiRadius.lg)),
          child: const Column(children: [
            Icon(Icons.storefront_outlined, size: 34, color: EngiColors.accentDark),
            SizedBox(height: 8), Text('No available listings.'),
          ]))
      else LayoutBuilder(builder: (context, area) {
        final width = EngiBrowseMetrics.cardWidth(area.maxWidth);
        final height = EngiBrowseMetrics.cardHeight(context, width);
        return Wrap(spacing: EngiBrowseMetrics.gap, runSpacing: EngiBrowseMetrics.gap,
          children: [for (final item in items) SizedBox(width: width, height: height,
            child: EngiProductCard(
              key: ValueKey(item['id']), name: item['title']?.toString() ?? 'Component',
              category: item['categoryName']?.toString() ?? 'Student listing',
              supplier: profile.name, price: item['priceIls'], imageUrl: photos[item['id']],
              marketplace: true, isStudentListing: true,
              condition: item['itemCondition']?.toString(),
              onDetails: () => onOpen(item['id'].toString()),
            ),
          )]);
      }),
    ]);
  }
}
