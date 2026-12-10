import 'package:flutter/material.dart';
import 'public_profile_screen.dart';
import '../services/auth_session.dart';
import '../services/favorites_store.dart';
import '../services/home_products.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../design_system/widgets/favorite_button.dart';
import '../design_system/widgets/engi_quick_view.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, required this.store, this.onDetails});
  final FavoritesStore store;
  final ValueChanged<String>? onDetails;
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}
class _FavoritesScreenState extends State<FavoritesScreen> {
  final _api = AuthApi();
  late Future<List<Map<String, dynamic>>> _products;
  @override
  void initState() {
    super.initState();
    _products = loadHomeProducts(_api);
    widget.store.load();
  }

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }

  void _refresh() {
    setState(() => _products = loadHomeProducts(_api));
    widget.store.load();
  }

  @override
  Widget build(BuildContext context) => EngiPageScroll(
    maxWidth: 1180, showBackToTop: true,
    child: ListenableBuilder(listenable: widget.store, builder: (context, _) =>
      FutureBuilder(future: _products, builder: (context, snapshot) {
        final store = widget.store;
        final products = {for (final p in snapshot.data ?? <Map<String,dynamic>>[])
          p['isStudentListing'] == true ? '${p['id']}' : 'catalog:${p['id']}': p};
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('My favorites (${store.keys.length})', style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary))),
            IconButton(onPressed: _refresh, tooltip: 'Refresh favorites', icon: const Icon(Icons.refresh)),
          ]),
          const SizedBox(height: 12),
          if (store.loading || snapshot.connectionState != ConnectionState.done)
            const Center(child: CircularProgressIndicator())
          else if (store.error != null || snapshot.hasError)
            TextButton(onPressed: _refresh, child: const Text('Could not load favorites. Retry'))
          else if (store.keys.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(24), child: Center(
              child: Text('No favorites yet. Save components using the heart icon.'))))
          else LayoutBuilder(builder: (context, area) {
            final columns = EngiProductCard.previewColumns(area.maxWidth);
            final width = (area.maxWidth - (columns - 1) * 16) / columns;
            final height = EngiProductCard.previewHeight(context, width);
            return Wrap(spacing: 16, runSpacing: 16, children: [
              for (final key in store.keys)
                SizedBox(width: width, height: height,
                  child: products[key] == null
                    ? Card(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Text('Product currently unavailable'),
                        FavoriteButton(store: store, productKey: key),
                      ]))
                    : _card(products[key]!, key)),
            ]);
          }),
        ]);
      })),
  );

  Widget _card(Map<String, dynamic> product, String key) {
    final name = '${product['name']}';
    final category = '${product['categoryName']}';
    final supplier = product['supplierName']?.toString() ?? '';
    final cover = product['resolvedImageUrl'] as String?;
    final condition = product['itemCondition']?.toString();
    void details() => widget.onDetails?.call('${product['id']}');
    return EngiProductCard(name: name, category: category, supplier: supplier,
      price: product['priceNis'], imageUrl: cover, onDetails: details,
      marketplace: true, reserveTitleSpace: true,
      isStudentListing: product['isStudentListing'] == true, condition: condition,
      sellerAvatarUrl: product['sellerAvatarUrl'] as String?,
      favorites: widget.store, favoriteKey: key,
      onSeller: product['isStudentListing'] == true && product['sellerId'] is String
        ? () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PublicProfileScreen(
            userId: product['sellerId'] as String, onListing: (id) => widget.onDetails?.call('listing:$id'))))
        : null,
      onQuickView: () => showEngiQuickView(context, name: name, category: category,
        supplier: supplier, price: product['priceNis'],
        images: product['resolvedImageUrls'] is List<String>
          ? product['resolvedImageUrls'] as List<String> : [?cover],
        description: product['description']?.toString() ?? '', condition: condition,
        onDetails: details));
  }
}
