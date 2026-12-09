import 'package:flutter/material.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/engi_loading_cards.dart';
import '../design_system/widgets/engi_reveal.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../services/favorites_store.dart';
import '../design_system/widgets/engi_recent_products_slider.dart';
import '../design_system/widgets/engi_quick_view.dart';
import 'public_profile_screen.dart';
import '../design_system/widgets/engi_hero_slider.dart';
import '../design_system/widgets/engi_latest_project.dart';
import '../design_system/widgets/engi_home_ai_tools.dart';
import 'ai_tools_screen.dart';
import '../utils/latest_components.dart';
import '../services/auth_session.dart';
import '../services/home_products.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onNavigate, required this.onProductDetails, required this.onAiTool, this.catalogRevision = 0, this.favorites});

  final FavoritesStore? favorites;
  final int catalogRevision;
  final ValueChanged<int> onNavigate;
  final ValueChanged<String> onProductDetails;
  final ValueChanged<AiToolsView> onAiTool;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _api = AuthApi();
  late Future<List<Map<String, dynamic>>> _catalog;

  @override
  void initState() {
    super.initState();
    _catalog = _loadCatalog();
  }

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.catalogRevision != widget.catalogRevision) {
      _catalog = _loadCatalog();
    }
  }

  Future<List<Map<String, dynamic>>> _loadCatalog() => loadHomeProducts(_api);

  Widget _product(Map<String, dynamic> product) {
    final student = product['isStudentListing'] == true;
    final seller = product['sellerId'];
    final name = '${product['name']}';
    final category = '${product['categoryName']}';
    final supplier = product['supplierName']?.toString() ?? '';
    final condition = product['itemCondition']?.toString();
    final cover = product['resolvedImageUrl'] as String?;
    final images = product['resolvedImageUrls'] is List<String>
      ? product['resolvedImageUrls'] as List<String> : [?cover];
    void details() => widget.onProductDetails('${product['id']}');
    return EngiProductCard(
      key: ValueKey(product['id']), name: name, category: category,
      supplier: supplier, price: product['priceNis'], imageUrl: cover,
      reserveTitleSpace: true, marketplace: true,
      favorites: widget.favorites,
      favoriteKey: student ? '${product['id']}' : 'catalog:${product['id']}',
      isStudentListing: student, condition: condition,
      onSeller: student && seller is String ? () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PublicProfileScreen(
          userId: seller, onListing: (id) {
            if (mounted) widget.onProductDetails('listing:$id');
          },
        ))) : null,
      onQuickView: () => showEngiQuickView(context, name: name,
        category: category, supplier: supplier, price: product['priceNis'],
        images: images, description: product['description']?.toString() ?? '',
        condition: condition, onDetails: details),
      onDetails: details,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, viewport) {
      return EngiPageScroll(
        maxWidth: EngiContent.maxWidth,
        showBackToTop: true,
        padding: EdgeInsets.all(EngiContent.insetFor(viewport.maxWidth)),
        child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _catalog,
              builder: (context, snapshot) {
                final items = snapshot.data ?? [];
                final preview = latestComponents(items, limit: 12);
                final header = Row(children: [
                      Expanded(child: Text('Recently added',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontFamily: 'EngiSerif', fontFamilyFallback: const ['Georgia', 'serif'], fontWeight: FontWeight.w700,
                          color: EngiColors.primary))),
                      IconButton(
                        tooltip: 'Refresh recently added components',
                        onPressed: snapshot.connectionState == ConnectionState.done
                            ? () => setState(() => _catalog = _loadCatalog())
                            : null,
                        icon: const Icon(Icons.refresh, size: 20),
                      ),
                      TextButton(onPressed: () => widget.onNavigate(2),
                        child: const Text('View marketplace')),
                    ]);
                return Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EngiHeroSlider(onNavigate: widget.onNavigate),
                    const SizedBox(height: 24),
                    if (snapshot.connectionState != ConnectionState.done || snapshot.hasError || preview.isEmpty)
                      header,
                    if (snapshot.connectionState != ConnectionState.done || snapshot.hasError || preview.isEmpty)
                      const SizedBox(height: 12),
                    if (snapshot.connectionState != ConnectionState.done)
                      const EngiLoadingCards()
                    else if (snapshot.hasError)
                      TextButton(onPressed: () => setState(() => _catalog = _loadCatalog()),
                        child: const Text('Catalog unavailable. Retry'))
                    else if (preview.isEmpty)
                      const Text('No marketplace products yet.')
                    else
                      EngiRecentProductsSlider(header: header,
                        heightForWidth: (context, width) => EngiProductCard.previewHeight(context, width) + 28,
                        cards: [for (final product in preview) _product(product)]),
                    const SizedBox(height: 28),
                    EngiReveal(child: EngiLatestProject(onBrowse: () => widget.onNavigate(1))),
                    const SizedBox(height: 28),
                    EngiHomeAiTools(onOpen: widget.onAiTool),
                  ],
                );
              },
            ),
      );
    });
  }
}
