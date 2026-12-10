import 'package:flutter/material.dart';
import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_browse_layout.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../models/profile_identity.dart';
import '../services/auth_session.dart';
import '../services/favorites_store.dart';
import '../design_system/widgets/engi_quick_view.dart';
import '../design_system/widgets/engi_hover.dart';

class ProfilePortfolioStats extends StatelessWidget {
  const ProfilePortfolioStats({super.key, required this.projectCount, required this.listingCount,
    this.onProjects, this.onListings});
  final int? projectCount;
  final int listingCount;
  final VoidCallback? onProjects, onListings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget metric(IconData icon, String label, int? count, VoidCallback? onTap) => EngiHover(
      scale: 1.025, scrollAware: true,
      child: Material(type: MaterialType.transparency, child: InkWell(
        onTap: onTap, borderRadius: BorderRadius.circular(8),
        mouseCursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
        child: Padding(padding: const EdgeInsets.all(4), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 22, color: EngiColors.accentDark),
        const SizedBox(height: 6),
        Text(count?.toString() ?? '—', style: theme.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700, color: EngiColors.primary)),
        Text(label, style: theme.textTheme.bodySmall),
      ])))));
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EngiColors.accent.withValues(alpha: .06),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(EngiRadius.lg)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: metric(Icons.folder_outlined, 'Published projects', projectCount, onProjects)),
        const SizedBox(width: 12),
        Expanded(child: metric(Icons.storefront_outlined, 'Available listings', listingCount, onListings)),
      ]),
    );
  }
}

class ProfilePortfolioListings extends StatelessWidget {
  const ProfilePortfolioListings({super.key, required this.profile, required this.onOpen,
    this.favorites, this.onRefresh, this.refreshing = false});
  final ProfileIdentity profile;
  final ValueChanged<String> onOpen;
  final FavoritesStore? favorites;
  final VoidCallback? onRefresh;
  final bool refreshing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = profile.listings;
    final api = AuthApi();
    final photos = {for (final item in items) item['id']:
      ((item['imageUrls'] as List?) ?? const []).map(api.resolveListingImage).whereType<String>().toList()};
    api.close();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text('Published listings (${items.length})', style: theme.textTheme.headlineSmall?.copyWith(
          fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: EngiColors.primary))),
        if (onRefresh != null) IconButton(tooltip: 'Refresh published listings',
          onPressed: refreshing ? null : onRefresh, icon: refreshing
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.refresh)),
      ]),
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
              supplier: profile.name, price: item['priceIls'], imageUrl: photos[item['id']]?.firstOrNull,
              sellerAvatarUrl: profile.avatarUrl,
              favorites: favorites, favoriteKey: 'listing:${item['id']}',
              onQuickView: () => showEngiQuickView(context,
                name: item['title']?.toString() ?? 'Component',
                category: item['categoryName']?.toString() ?? 'Student listing',
                supplier: profile.name, price: item['priceIls'],
                images: photos[item['id']] ?? const [], description: item['description']?.toString() ?? '',
                condition: item['itemCondition']?.toString(),
                onDetails: () => onOpen(item['id'].toString())),
              marketplace: true, isStudentListing: true,
              condition: item['itemCondition']?.toString(),
              onDetails: () => onOpen(item['id'].toString()),
            ),
          )]);
      }),
    ]);
  }
}
