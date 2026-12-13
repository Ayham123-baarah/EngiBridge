import '../l10n/engi_localization.dart';
import 'package:flutter/material.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/engi_loading_cards.dart';
import '../design_system/widgets/engi_reveal.dart';
import '../design_system/widgets/engi_section_heading.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../services/favorites_store.dart';
import '../design_system/widgets/engi_recent_products_slider.dart';
import '../design_system/widgets/engi_quick_view.dart';
import 'public_profile_screen.dart';
import '../design_system/widgets/engi_hero_slider.dart';
import '../design_system/widgets/engi_carousel_clock.dart';
import 'home_latest_projects.dart';
import '../services/project_favorites_store.dart';
import '../models/hardware_project.dart';
import '../design_system/widgets/engi_home_ai_tools.dart';
import 'ai_tools_screen.dart';
import '../utils/latest_components.dart';
import '../services/auth_session.dart';
import '../services/home_products.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onNavigate, required this.onProductDetails, required this.onAiTool, this.catalogRevision = 0, this.favorites, this.active = true,
    this.projectFavorites, this.projectRevision = 0, this.onProjectSavedChanged, this.onBrowseProjects, this.onOpenProject});

  final FavoritesStore? favorites;
  final ProjectFavoritesStore? projectFavorites;
  final int projectRevision;
  final VoidCallback? onProjectSavedChanged, onBrowseProjects;
  final ValueChanged<HardwareProject>? onOpenProject;
  final int catalogRevision;
  final bool active;
  final ValueChanged<int> onNavigate;
  final ValueChanged<String> onProductDetails;
  final ValueChanged<AiToolsView> onAiTool;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _api = AuthApi();
  late final EngiCarouselClock _carouselClock;
  late Future<List<Map<String, dynamic>>> _catalog;
  List<Map<String, dynamic>>? _cached;
  DateTime? _loadedAt;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _carouselClock = EngiCarouselClock(active: widget.active);
    _catalog = _loadCatalog();
  }

  @override
  void dispose() {
    _carouselClock.dispose();
    _api.close();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _carouselClock.active = widget.active;
    if (oldWidget.catalogRevision != widget.catalogRevision ||
        (!oldWidget.active && widget.active && (_loadedAt == null ||
          DateTime.now().difference(_loadedAt!) >= const Duration(minutes: 1)))) {
      _catalog = _loadCatalog();
    }
  }

  Future<List<Map<String, dynamic>>> _loadCatalog() async {
    final request = ++_request;
    final rows = await loadHomeProducts(_api);
    if (mounted && request == _request) {
      _cached = rows;
      _loadedAt = DateTime.now();
    }
    return rows;
  }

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
      sellerAvatarUrl: product['sellerAvatarUrl'] as String?,
      onSeller: student && seller is String ? () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PublicProfileScreen(
          userId: seller, favorites: widget.favorites, projectFavorites: widget.projectFavorites,
           onSavedChanged: widget.onProjectSavedChanged, onListing: (id) {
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
    return LayoutBuilder(builder: (context, viewport) {
      return EngiPageScroll(
        maxWidth: EngiContent.maxWidth,
        showBackToTop: true,
        padding: EdgeInsets.all(EngiContent.insetFor(viewport.maxWidth)),
        child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _catalog,
              builder: (context, snapshot) {
                final cached = _cached ?? snapshot.data;
                final loading = snapshot.connectionState != ConnectionState.done;
                final items = cached ?? [];
                final preview = latestComponents(items, limit: 12);
                final header = EngiSectionHeading(
                  title: 'Recently added',
                  subtitle: 'Discover the latest components and student listings.',
                  actions: [
                    IconButton(
                      tooltip: 'Refresh recently added components',
                      onPressed: snapshot.connectionState == ConnectionState.done
                        ? () => setState(() => _catalog = _loadCatalog()) : null,
                      icon: const Icon(Icons.refresh, size: 20),
                    ),
                    TextButton(onPressed: () => widget.onNavigate(2),
                      child: const EngiText('View marketplace')),
                  ]);
                return Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RepaintBoundary(child: EngiHeroSlider(onNavigate: widget.onNavigate, clock: _carouselClock)),
                    const SizedBox(height: 22),
                    if (preview.isEmpty)
                      header,
                    if (preview.isEmpty)
                      const SizedBox(height: 12),
                    if (loading && cached != null)
                      const LinearProgressIndicator(minHeight: 2),
                    if (snapshot.hasError)
                      TextButton(onPressed: () => setState(() => _catalog = _loadCatalog()),
                        child: const Text('Catalog unavailable. Retry')),
                    if (loading && cached == null)
                      const EngiLoadingCards()
                    else if (preview.isEmpty && !snapshot.hasError)
                      const EngiText('No marketplace products yet.')
                    else if (preview.isNotEmpty)
                      RepaintBoundary(child: EngiRecentProductsSlider(header: header, showControls: false, showNavigationArrows: false, autoplayInitially: true, clock: _carouselClock,
                        heightForWidth: (context, width) => EngiProductCard.previewHeight(context, width) + 14,
                        cards: [for (final product in preview) _product(product)])),
                    const SizedBox(height: 28),
                    EngiReveal(child: HomeLatestProjects(
                      onBrowse: widget.onBrowseProjects ?? () => widget.onNavigate(1),
                       onOpenProject: widget.onOpenProject,
                      favorites: widget.favorites, projectFavorites: widget.projectFavorites,
                      onSavedChanged: widget.onProjectSavedChanged,
                      refreshVersion: widget.projectRevision, active: widget.active)),
                    const SizedBox(height: 36),
                    EngiHomeAiTools(onOpen: widget.onAiTool),
                  ],
                );
              },
            ),
      );
    });
  }
}
