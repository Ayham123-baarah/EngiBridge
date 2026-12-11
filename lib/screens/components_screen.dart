import '../models/profile_identity.dart';
import 'package:flutter/material.dart';
import 'public_profile_screen.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/engi_details_layout.dart';
import '../design_system/widgets/engi_back_to_top.dart';
import '../design_system/widgets/engi_loading_cards.dart';
import '../design_system/widgets/engi_notice.dart';
import '../design_system/widgets/engi_workspace_header.dart';
import '../design_system/widgets/engi_browse_layout.dart';
import '../services/auth_session.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../services/favorites_store.dart';
import '../services/project_favorites_store.dart';
import '../design_system/widgets/engi_quick_view.dart';
import '../design_system/widgets/engi_product_details.dart';
import '../design_system/widgets/listing_photo_gallery.dart';
import '../design_system/widgets/favorite_button.dart';

import '../design_system/design_tokens.dart';
import '../utils/marketplace_sort.dart';
import '../utils/marketplace_filter.dart';
import '../utils/marketplace_search.dart';
import '../design_system/widgets/engi_animated_count.dart';
import '../utils/related_components.dart';
import 'marketplace_screen.dart';
import '../services/marketplace_repository.dart';
import 'package:url_launcher/url_launcher.dart';


class ComponentsScreen extends StatefulWidget {
  const ComponentsScreen({super.key, this.initialSearch = '', this.initialComponentId, this.displayName, this.catalogRevision = 0, this.api, this.favorites, this.onOpenFavorites, this.marketplaceRepository = const MarketplaceRepository(), this.active = true,
    this.navigationRequest = 0, this.onCatalogChanged,
    this.projectFavorites, this.onProjectSavedChanged});

  /// Optional API client for tests; the screen owns its lifetime.
  final AuthApi? api;
  final FavoritesStore? favorites;
  final ProjectFavoritesStore? projectFavorites;
  final VoidCallback? onProjectSavedChanged;
  final VoidCallback? onOpenFavorites;
  final MarketplaceRepository marketplaceRepository;
  final bool active;
  final int navigationRequest;
  final VoidCallback? onCatalogChanged;

  final int catalogRevision;
  final String? displayName;

  final String initialSearch;
  final String? initialComponentId;

  @override
  State<ComponentsScreen> createState() => _ComponentsScreenState();
}

class _ComponentsScreenState extends State<ComponentsScreen> {
  late Future<_Catalog> _future;
  _Catalog? _cachedCatalog;
  DateTime? _loadedAt;
  int _fetchVersion = 0;
  bool _visitedListings = false;
  final _searchController = TextEditingController();
  String _search = '';
  bool _mine = false;
  bool _saved = false;
  int _listingRevision = 0;
  final _recentSearches = <String>[];
  String _mode = 'all';
  bool _featuredOnly = false;
  String? _supplier;
  MarketplaceCondition _condition = MarketplaceCondition.any;
  final _minPrice = TextEditingController();
  final _maxPrice = TextEditingController();
  bool _showFilters = true;
  bool _showMobileSidebar = false;
  bool _showDesktopSidebar = true;
  final _sidebarScroll = ScrollController();
  final _scroll = ScrollController();
  MarketplaceSort? _sort;
  MarketplaceSort get _effectiveSort => _sort ?? (marketplaceSearchWords(_search).isEmpty
    ? MarketplaceSort.newest : MarketplaceSort.bestMatch);
  int? _categoryId;
  int? _subcategoryId;
  Map<String, dynamic>? _details;
  String? _pendingComponentId;
  final _recentViews = <String>[];
  void _remember(Map<String, dynamic> product) {
    final id = product['catalog_id'].toString();
    _recentViews.remove(id);
    _recentViews.insert(0, id);
    if (_recentViews.length > 8) _recentViews.removeLast();
  }
  void _openDetails(Map<String, dynamic> product) {
    setState(() { _remember(product); _details = product; });
  }

  @override
  void initState() {
    super.initState();
    _pendingComponentId = widget.initialComponentId;
    _search = widget.initialSearch.trim();
    _searchController.text = _search;
    _future = _fetch();
  }

  @override
  void didUpdateWidget(covariant ComponentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final requestedNavigation = oldWidget.navigationRequest != widget.navigationRequest;
    if (requestedNavigation) {
      _mine = false;
      _saved = false;
      _details = null;
      _resetBrowseFilters();
      _search = widget.initialSearch.trim();
      _searchController.text = _search;
      _pendingComponentId = widget.initialComponentId;
      final cached = _cachedCatalog;
      if (cached != null) _resolvePending(cached);
    }
    if (oldWidget.catalogRevision != widget.catalogRevision ||
        (!oldWidget.active && widget.active && _isStale) ||
        (requestedNavigation && _pendingComponentId != null)) {
      _future = _fetch();
    }
  }

  @override
  void dispose() {
    _api.close();
    _searchController.dispose();
    _minPrice.dispose();
    _maxPrice.dispose();
    _scroll.dispose();
    _sidebarScroll.dispose();
    super.dispose();
  }

  // Component data is served ONLY by NestJS/PostgreSQL.
  late final AuthApi _api = widget.api ?? AuthApi();

  Future<List<Map<String, dynamic>>> _rows(String route) async {
    final payload = await _api.request('GET', route);
    final items = payload['items'];
    if (items is! List) {
      throw const FormatException('Invalid catalog response');
    }
    return items.map((value) => Map<String, dynamic>.from(value as Map)).toList();
  }

  bool get _isStale => _loadedAt == null ||
      DateTime.now().difference(_loadedAt!) >= const Duration(minutes: 1);

  void _resolvePending(_Catalog data) {
    final requestedId = _pendingComponentId;
    if (requestedId == null) return;
    final match = data.products.where((p) => p['catalog_id']?.toString() == requestedId).firstOrNull;
    if (match == null) return;
    _details = match;
    _remember(match);
    _pendingComponentId = null;
  }

  Future<_Catalog> _fetch() async {
    final version = ++_fetchVersion;
    final results = await Future.wait([
      _rows('/catalog/categories'),
      _rows('/catalog/subcategories'),
      _rows('/catalog/components'),
      _rows('/marketplace/approved'),
    ]);
    final cats = results[0].map((c) => {
      'id': c['id'], 'name': c['name'], 'sort_order': c['sortOrder'],
    }).toList();
    final subs = results[1].map((s) => {
      'id': s['id'], 'category_id': s['categoryId'], 'name': s['name'],
    }).toList();
    final products = results[2].map((p) => <String, dynamic>{
      'catalog_id': p['id'],
      'name': p['name'],
      'category_id': p['categoryId'],
      'subcategory_id': p['subcategoryId'],
      'price_nis': p['priceNis'],
      'image_url': _api.resolveCatalogImage(p['imageUrl']),
      'description': p['description'],
      'specifications': p['specifications'],
      'datasheet_url': p['datasheetUrl'],
      'supplier_name': p['supplierName'],
      'supplier_product_url': p['supplierProductUrl'],
      'featured': p['featured'],
      'created_at': p['createdAt'],
    }).toList();
    for (final p in results[3]) {
      final images = (p['imageUrls'] is List ? p['imageUrls'] as List : const [])
          .map(_api.resolveListingImage).whereType<String>().toList();
      products.add(<String, dynamic>{
        'catalog_id': 'listing:${p['id']}',
        'name': p['title'],
        'category_id': p['categoryId'],
        'subcategory_id': p['subcategoryId'],
        'price_nis': p['priceIls'],
        'image_url': images.firstOrNull,
        'listing_images': images,
        'description': p['description'],
        'specifications': p['specifications'],
        'supplier_name': (p['seller'] as Map?)?['name'] ?? 'Student seller',
        'seller_id': (p['seller'] as Map?)?['id'],
        'seller_avatar_url': ProfileIdentity.mediaUrl((p['seller'] as Map?)?['avatarUrl']),
        'listing_id': p['id'],
        'supplier_product_url': null,
        'featured': false,
        'created_at': p['createdAt'],
        'is_student_listing': true,
        'item_condition': p['itemCondition'],
        'quantity_available': p['quantityAvailable'],
      });
    }
    products.sort((a, b) => '${a['name']}'.compareTo('${b['name']}'));
    final data = _Catalog(cats, subs, products);
    if (mounted && version == _fetchVersion) {
      _cachedCatalog = data;
      _loadedAt = DateTime.now();
      if (_details != null) {
        final id = _details!['catalog_id'];
        _details = products.where((p) => p['catalog_id'] == id).firstOrNull;
      }
      _resolvePending(data);
      _pendingComponentId = null;
    }
    return data;
  }

  void _refresh() {
    if (_saved) widget.favorites?.load();
    setState(() {
      _details = null;
      _future = _fetch();
    });
  }

  _Catalog _browseCatalog(_Catalog data) {
    if (!_saved) return data;
    final store = widget.favorites;
    return _Catalog(data.categories, data.subcategories, [
      for (final product in data.products)
        if (store?.contains(product['is_student_listing'] == true
          ? '${product['catalog_id']}' : 'catalog:${product['catalog_id']}') == true)
          product,
    ]);
  }

  void _resetBrowseFilters() {
    _mode = 'all';
    _featuredOnly = false;
    _supplier = null;
    _categoryId = null;
    _subcategoryId = null;
    _condition = MarketplaceCondition.any;
    _sort = null;
    _search = '';
    _searchController.clear();
    _minPrice.clear();
    _maxPrice.clear();
    _showMobileSidebar = false;
  }

  void _showFavorites() {
    final store = widget.favorites;
    if (store == null) {
      widget.onOpenFavorites?.call();
      return;
    }
    if (_saved) return;
    setState(() {
      _mine = false;
      _saved = true;
      _details = null;
      _resetBrowseFilters();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (!store.ready) store.load();
  }

  void _showExplore() {
    if (!_mine && !_saved) return;
    setState(() {
      _mine = false;
      _saved = false;
      _resetBrowseFilters();
      if (_isStale) _future = _fetch();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _manageMyListings({bool create = false}) async {
    if (create) {
      final created = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (routeContext) => CreateListingPage(
          repository: widget.marketplaceRepository,
          onSubmitted: (_) => Navigator.of(routeContext).pop(true),
          onCancel: () => Navigator.of(routeContext).pop(false),
        ),
      ));
      if (!mounted || created != true) return;
    }
    if (!mounted) return;
    if (_mine && !create && _details == null) return;
    setState(() {
      _mine = true;
      _visitedListings = true;
      _saved = false;
      _details = null;
      _resetBrowseFilters();
      if (create) _listingRevision++;
    });
    if (create) {
      widget.onCatalogChanged?.call();
      EngiNotice.show(context, 'Listing submitted for admin review.', kind: EngiNoticeKind.success);
    }
  }

  void _selectCategory(Object? id) {
    setState(() {
      _categoryId = id == null ? null : _id(id);
      _subcategoryId = null;
      _showMobileSidebar = false;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _updateSearch(String value) {
    setState(() {
      _search = value;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _submitSearch(String value) {
    final query = value.trim();
    setState(() {
      _recentSearches.removeWhere((item) => item.toLowerCase() == query.toLowerCase());
      if (query.isNotEmpty) {
        _recentSearches.insert(0, query);
        if (_recentSearches.length > 6) _recentSearches.removeLast();
      }
      _search = query;
      _searchController.text = query;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    FocusScope.of(context).unfocus();
  }

  static int _id(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? -1;

  String _price(dynamic value) => EngiProductCard.formatPrice(value);

  Widget _image(String url) => Container(
    color: Colors.white,
    width: double.infinity,
    child: Image.network(
      url,
      key: ValueKey(url),
      fit: BoxFit.contain,
      gaplessPlayback: false,
      webHtmlElementStrategy: EngiProductCard.imageStrategy(url),
      loadingBuilder: (context, child, progress) => progress == null
          ? child : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      errorBuilder: (_, _, _) => const Center(
        child: Icon(Icons.image_not_supported_outlined, size: 40, color: Colors.grey),
      ),
    ),
  );

  Widget _productImage(Map<String, dynamic> product) {
    final url = product['image_url']?.toString();
    if (url != null && url.startsWith('http')) return _image(url);
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      alignment: Alignment.center,
      child: const Icon(Icons.precision_manufacturing_outlined, size: 54),
    );
  }

  double? _priceBound(TextEditingController controller) {
    final text = controller.text.trim();
    final value = double.tryParse(text);
    return value != null && value.isFinite && value >= 0 ? value : null;
  }

  String? get _priceError {
    if ((_minPrice.text.trim().isNotEmpty && _priceBound(_minPrice) == null) ||
        (_maxPrice.text.trim().isNotEmpty && _priceBound(_maxPrice) == null)) {
      return 'Enter valid non-negative prices.';
    }
    final min = _priceBound(_minPrice);
    final max = _priceBound(_maxPrice);
    if (min != null && max != null && min > max) return 'Minimum price must not exceed maximum price.';
    return null;
  }

  List<Map<String, dynamic>> _filtered(_Catalog data) {
    if (_priceError != null) return [];
    return filterMarketplace(data.products, query: _search,
      source: _mode == 'student' ? MarketplaceSource.students
        : _mode == 'supplier' ? MarketplaceSource.suppliers : MarketplaceSource.all,
      condition: _condition, featuredOnly: _featuredOnly,
      supplier: _supplier, categoryId: _categoryId, subcategoryId: _subcategoryId,
      minPrice: _priceBound(_minPrice), maxPrice: _priceBound(_maxPrice),
      sort: _effectiveSort, categoryName: data.category, subcategoryName: data.subcategory);
  }

  void _clearFilters() {
    setState(_resetBrowseFilters);
  }

  String _heading(_Catalog data) {
    if (_supplier != null) return _supplier!;
    if (_subcategoryId != null) return data.subcategory(_subcategoryId!);
    if (_categoryId != null) return data.category(_categoryId!);
    return switch (_mode) {
      'student' => 'Student listings',
      'supplier' => 'Store products',
      _ => _featuredOnly ? 'Featured components' : 'All products',
    };
  }

  Widget _card(Map<String, dynamic> product, _Catalog data, {bool horizontal = false}) {
    final student = product['is_student_listing'] == true;
    final category = student && product['category_id'] == null
      ? 'Student listing' : data.category(_id(product['category_id']));
    final name = '${product['name']}';
    final supplier = product['supplier_name']?.toString() ?? '';
    final cover = product['image_url']?.toString();
    final condition = product['item_condition']?.toString();
    final images = product['listing_images'] is List<String>
      ? product['listing_images'] as List<String> : [?cover];
    final seller = product['seller_id'];
    void details() {
      if (mounted) _openDetails(product);
    }
    return EngiProductCard(
      key: ValueKey(product['catalog_id']),
      name: name, category: category, supplier: supplier,
      price: product['price_nis'], imageUrl: cover,
      reserveTitleSpace: true, horizontal: horizontal, marketplace: true,
      favorites: widget.favorites,
      favoriteKey: student ? '${product['catalog_id']}' : 'catalog:${product['catalog_id']}',
      isStudentListing: student, condition: condition,
      sellerAvatarUrl: product['seller_avatar_url'] as String?,
      onSeller: student && seller is String ? () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PublicProfileScreen(
          userId: seller, favorites: widget.favorites, projectFavorites: widget.projectFavorites,
           onSavedChanged: widget.onProjectSavedChanged, onListing: (id) {
            if (!mounted) return;
            final match = data.products.where((p) => p['listing_id'] == id).firstOrNull;
            if (match != null) {
              _openDetails(match);
            } else {
              _refresh();
            }
          },
        ))) : null,
      onQuickView: () => showEngiQuickView(context, name: name,
        category: category, supplier: supplier, price: product['price_nis'],
        images: images, description: product['description']?.toString() ?? '',
        condition: condition, onDetails: details),
      onDetails: details,
    );
  }

  Widget _filterField<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?>? onChanged,
  }) => EngiBrowseSelect<T>(label: label, value: value, items: items, onChanged: onChanged);

  Widget _marketSearch(_Catalog data) => EngiWorkspaceHeader(controller: _searchController,
              showWelcome: false, inline: true,
              hint: _mine ? 'Search my listings...' : _saved ? 'Search favorites...' : 'Search components...',
              searchTooltip: _mine ? 'Search my listings' : _saved ? 'Search favorites' : 'Search marketplace',
              onChanged: _updateSearch,
              suggestions: _mine ? null : (query) => marketplaceProductSuggestions(_browseCatalog(data).products, query)
                .map((p) => EngiSearchSuggestion(id: '${p['catalog_id']}', name: '${p['name']}',
                  price: _price(p['price_nis']), imageUrl: p['image_url']?.toString(),
                  supplier: p['supplier_name']?.toString() ?? '')).toList(),
              onSuggestionSelected: (option) {
                final product = data.products.where((p) => '${p['catalog_id']}' == option.id).firstOrNull;
                if (product == null) return;
                _submitSearch(option.name);
                _openDetails(product);
              },
              recentSearches: _recentSearches,
              onSubmitted: _submitSearch,
              onClear: () {
                _searchController.clear();
                _updateSearch('');
              });

  Widget _marketHeader(_Catalog data, {required bool desktop}) {
    final tabs = EngiBrowseTabs(compact: true, selectedIndex: _mine ? 1 : _saved ? 2 : 0, items: [
      EngiBrowseTabItem('Explore components', Icons.explore_outlined, _showExplore),
      EngiBrowseTabItem('My listings', Icons.folder_open_outlined, () => _manageMyListings()),
      if (widget.favorites != null || widget.onOpenFavorites != null)
        EngiBrowseTabItem('Favorites', Icons.favorite_border, _showFavorites),
    ]);
    final search = _marketSearch(data);
    final toolbar = Row(children: [
      Expanded(child: search),
      if (!_mine) ...[
        const SizedBox(width: 8),
        OutlinedButton.icon(
          onPressed: () {
            setState(() {
              if (desktop) {
                _showDesktopSidebar = !_showDesktopSidebar;
              } else {
                _showMobileSidebar = !_showMobileSidebar;
              }
            });
            if (!desktop && _showMobileSidebar && _scroll.hasClients) {
              _scroll.jumpTo(0);
            }
          },
          icon: const Icon(Icons.tune, size: 18),
          label: const Text('Filters'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44),
            backgroundColor: (desktop ? _showDesktopSidebar : _showMobileSidebar)
              ? EngiColors.accent.withValues(alpha: .10) : null,
            padding: const EdgeInsets.symmetric(horizontal: 10)),
        ),
      ],
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      EngiBrowseHeading(compact: true, eyebrow: 'ENGINEERING MARKETPLACE', title: 'Marketplace',
        subtitle: 'Find, buy, and share engineering components.',
        actions: EngiBrowseAction(label: 'Sell a component', onPressed: () => _manageMyListings(create: true))),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, area) => area.maxWidth >= 960
        ? Row(children: [
            Expanded(flex: 6, child: tabs),
            const SizedBox(width: 16),
            Expanded(flex: 5, child: toolbar),
          ])
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            tabs, const SizedBox(height: 8), toolbar,
          ])),
      const SizedBox(height: 14),
    ]);
  }

  Widget _activeFilters(_Catalog data) {
    final entries = <(String, VoidCallback)>[
      if (_search.trim().isNotEmpty)
        ('Search: ${_search.trim()}', () => _updateSearch('')),
      if (_supplier != null)
        ('Store: $_supplier', () => setState(() => _supplier = null)),
      if (_categoryId != null)
        (data.category(_categoryId!), () => setState(() {
          _categoryId = null;
          _subcategoryId = null;
        })),
      if (_subcategoryId != null)
        (data.subcategory(_subcategoryId!), () => setState(() => _subcategoryId = null)),
      if (_condition != MarketplaceCondition.any)
        (_condition == MarketplaceCondition.newItem ? 'Condition: New' : 'Condition: Used',
          () => setState(() => _condition = MarketplaceCondition.any)),
      if (_minPrice.text.trim().isNotEmpty)
        ('Min: ₪${_minPrice.text.trim()}', () => setState(() => _minPrice.clear())),
      if (_maxPrice.text.trim().isNotEmpty)
        ('Max: ₪${_maxPrice.text.trim()}', () => setState(() => _maxPrice.clear())),
      if (_featuredOnly)
        ('Featured', () => setState(() => _featuredOnly = false)),
    ];
    if (entries.isEmpty) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(top: 12),
      child: Wrap(spacing: 8, runSpacing: 6, children: [
        for (final entry in entries)
          InputChip(
            label: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 160),
              child: Text(entry.$1, maxLines: 1, overflow: TextOverflow.ellipsis)),
            onDeleted: () {
              entry.$2();
              if (_search.isEmpty) _searchController.clear();
            },
            deleteButtonTooltipMessage: 'Remove ${entry.$1} filter',
          ),
      ]));
  }

  Widget _filters(_Catalog data, int? category, int? subcategory, List<Map<String, dynamic>> subs) {
    final sourceAllowsCondition = _mode != 'supplier';
    Widget priceField(TextEditingController controller, String label) => TextField(
      controller: controller, keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: label, prefixText: '₪ ', isDense: true,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        constraints: const BoxConstraints(minHeight: 48),
        filled: true, fillColor: const Color(0xFFFFFBF3),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12)),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(child: Text('Filters', maxLines: 1,
              overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700))),
            TextButton(onPressed: _clearFilters,
              style: TextButton.styleFrom(minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              child: const Text('Reset all', maxLines: 1)),
            IconButton(tooltip: _showFilters ? 'Hide filters' : 'Show filters',
              onPressed: () => setState(() => _showFilters = !_showFilters),
              icon: Icon(_showFilters ? Icons.expand_less : Icons.expand_more, size: 20),
              style: IconButton.styleFrom(minimumSize: const Size(36, 40),
                padding: EdgeInsets.zero)),
          ]),
          if (_showFilters) ...[
            const SizedBox(height: 12),
            Text('Product source', style: Theme.of(context).textTheme.labelMedium),
            RadioGroup<String>(
              groupValue: _mode,
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _mode = value;
                  _supplier = null;
                  if (_mode == 'supplier') {
                    _condition = MarketplaceCondition.any;
                  }
                });
              },
              child: Column(children: [
                for (final tab in [
                  ('all', 'All products', data.products.length),
                  ('student', 'Student listings', data.products.where((p) => p['is_student_listing'] == true).length),
                  ('supplier', 'Store products', data.products.where((p) => p['is_student_listing'] != true).length),
                ])
                  RadioListTile<String>(
                    value: tab.$1, dense: true,
                    contentPadding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    title: Text('${tab.$2}  ${tab.$3}', style: const TextStyle(fontSize: 13)),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(builder: (context, area) {
              final taxonomyFields = <Widget>[
                _filterField<int>(label: 'Subcategory', value: subcategory ?? -1, items: [
                    DropdownMenuItem(value: -1, child: Text(category == null ? 'Select category first'
                      : subs.isEmpty ? 'No subcategories' : 'All subcategories', overflow: TextOverflow.ellipsis)),
                    for (final sub in subs) DropdownMenuItem(value: _id(sub['id']),
                      child: Text(sub['name'].toString(), overflow: TextOverflow.ellipsis)),
                  ], onChanged: category == null || subs.isEmpty ? null
                    : (value) => setState(() => _subcategoryId = value == -1 ? null : value)),
                _filterField<MarketplaceCondition>(label: 'Condition', value: _condition, items: const [
                    DropdownMenuItem(value: MarketplaceCondition.any, child: Text('Any condition')),
                    DropdownMenuItem(value: MarketplaceCondition.newItem, child: Text('New (student)')),
                    DropdownMenuItem(value: MarketplaceCondition.used, child: Text('Used (student)')),
                  ], onChanged: sourceAllowsCondition
                    ? (value) => setState(() => _condition = value ?? MarketplaceCondition.any) : null),
              ];
              final cols = area.maxWidth >= 620 ? 3 : 1;
              final width = (area.maxWidth - (cols - 1) * 12) / cols;
              final min = priceField(_minPrice, 'Min price');
              final max = priceField(_maxPrice, 'Max price');
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Wrap(spacing: 12, runSpacing: 12, children: [
                  for (final child in taxonomyFields) SizedBox(width: width, child: child),
                ]),
                const SizedBox(height: 14),
                if (area.maxWidth >= 620)
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: min), const SizedBox(width: 12),
                    Expanded(child: max),
                  ])
                else ...[
                  if (area.maxWidth >= 260)
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: min), const SizedBox(width: 12), Expanded(child: max),
                    ])
                  else ...[min, const SizedBox(height: 12), max],
                ],
              ]);
            }),
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: FilterChip(
              label: const Text('Featured only'), selected: _featuredOnly,
              onSelected: (value) => setState(() => _featuredOnly = value),
            )),
          ],
          if (_priceError != null) Padding(padding: const EdgeInsets.only(top: 8),
            child: Text(_priceError!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        ]);
  }

  IconData _categoryIcon(String name) {
    final n = name.toLowerCase();
    if (n.contains('sensor')) return Icons.sensors;
    if (n.contains('driver')) return Icons.developer_board_outlined;
    if (n.contains('motor') || n.contains('actuator')) return Icons.settings_outlined;
    if (n.contains('power') || n.contains('batter')) return Icons.battery_charging_full;
    if (n.contains('communication')) return Icons.wifi;
    if (n.contains('display')) return Icons.monitor;
    if (n.contains('wire') || n.contains('connector')) return Icons.cable;
    if (n.contains('mechanical')) return Icons.build_outlined;
    return Icons.memory;
  }

  Widget _sidebar(_Catalog data, int? category, int? subcategory,
      List<Map<String, dynamic>> subs) {
    Widget categoryTile(String name, int? id, IconData icon, int count) =>
      EngiBrowseCategoryTile(compact: true, label: name, icon: icon, count: count,
        selected: category == id, onTap: () => _selectCategory(id));
    return EngiBrowseSidebar(title: 'Categories', children: [
      categoryTile('All components', null, Icons.grid_view, data.products.length),
      for (final cat in data.categories)
        categoryTile(cat['name'].toString(), _id(cat['id']),
          _categoryIcon(cat['name'].toString()),
          data.products.where((p) => _id(p['category_id']) == _id(cat['id'])).length),
      if (!_saved) ...[
        const Divider(height: 16),
        _filters(data, category, subcategory, subs),
      ],
    ]);
  }

  Widget _grid(_Catalog data, {bool initialLoading = false, bool refreshing = false, Object? error}) {
    final browse = _browseCatalog(data);
    final items = _filtered(browse);
    final favorites = widget.favorites;
    final waitingForFavorites = _saved && favorites != null && !favorites.ready && favorites.loading;
    final favoritesError = _saved ? favorites?.error : null;
    final validCategory = data.categories.any((c) => _id(c['id']) == _categoryId)
        ? _categoryId : null;
    final subs = data.subcategories.where((c) =>
      _id(c['category_id']) == validCategory).toList();
    final validSub = subs.any((c) => _id(c['id']) == _subcategoryId)
        ? _subcategoryId : null;
    return LayoutBuilder(builder: (context, size) {
      final inset = size.maxWidth < 600 ? 10.0 : 12.0;
      final horizontalInset = EngiBrowseMetrics.horizontalInset(size.maxWidth);
      final contentWidth = size.maxWidth - 2 * horizontalInset;
      final desktop = EngiBrowseMetrics.desktop(contentWidth);
      Widget listings() => MarketplaceScreen(
              repository: widget.marketplaceRepository,
              workspaceRightInset: horizontalInset,
              searchQuery: _mine ? _search : '',
              active: widget.active && _mine,
              refreshVersion: widget.catalogRevision + _listingRevision,
              onListingsChanged: widget.onCatalogChanged,
              onClearWorkspaceSearch: () {
                _searchController.clear();
                _updateSearch('');
              },
              workspaceCategories: {
                for (final cat in data.categories)
                  _id(cat['id']): (cat['name'].toString(), _categoryIcon(cat['name'].toString())),
              },
            );
      final sidebarWidth = contentWidth >= 1050 ? 220.0 : 210.0;
      const gridGap = 14.0;
      const sidebarGap = 16.0;
      final showSidebar = desktop && _showDesktopSidebar;
      final productWidth = showSidebar ? contentWidth - sidebarWidth - sidebarGap : contentWidth;
      final cols = productWidth >= 900 ? 4 : productWidth >= 660 ? 3 : productWidth >= 440 ? 2 : 1;
      final cardWidth = (productWidth - (cols - 1) * gridGap) / cols;
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final cardHeight = (cardWidth < 214 ? 374.0 : 318.0) + (scale > 1 ? (scale - 1) * 220 : 0);
      final textTheme = Theme.of(context).textTheme;
      final slivers = <Widget>[
        if (!desktop && _showMobileSidebar)
          SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.only(bottom: 12),
            child: _sidebar(browse, validCategory, validSub, subs))),
        SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.only(top: 2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 8,
            children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_saved ? 'Favorite components' : _heading(data), style: textTheme.titleMedium?.copyWith(
                  fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: EngiColors.primary)),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  if (!initialLoading) EngiAnimatedCount(value: items.length, style: textTheme.bodySmall),
                  Text(initialLoading ? 'Loading components…' : _saved ? (items.length == 1 ? ' favorite shown' : ' favorites shown') : ' items', style: textTheme.bodySmall),
                ]),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: 176, child: _filterField<MarketplaceSort>(
                label: 'Sort by', value: _effectiveSort,
                items: [for (final order in MarketplaceSort.values)
                  DropdownMenuItem(value: order, child: Text(order.label, overflow: TextOverflow.ellipsis))],
                onChanged: (value) {
                  if (value != null) setState(() => _sort = value);
                },
              )),
              const SizedBox(width: 4),
              IconButton(tooltip: _saved ? 'Refresh favorites' : 'Refresh marketplace', onPressed: refreshing ? null : _refresh, icon: const Icon(Icons.refresh)),
              ]),
            ]),
          _activeFilters(data),
          const SizedBox(height: 8),
        ]))),
        SliverToBoxAdapter(child: refreshing && !initialLoading
          ? const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator(minHeight: 2))
          : const SizedBox.shrink()),
        SliverToBoxAdapter(child: error != null
          ? Padding(padding: const EdgeInsets.only(bottom: 12), child: Row(children: [
              const Expanded(child: Text('Could not refresh components.')),
              TextButton(onPressed: _refresh, child: const Text('Try again')),
            ])) : const SizedBox.shrink()),
        if (initialLoading)
          const SliverToBoxAdapter(child: EngiLoadingCards())
        else if (waitingForFavorites)
          const SliverToBoxAdapter(child: EngiLoadingCards())
        else if (favoritesError != null)
          SliverToBoxAdapter(child: Card(child: Padding(
            padding: const EdgeInsets.all(32), child: Column(children: [
              const Icon(Icons.error_outline, size: 40), const SizedBox(height: 12),
              Text(favoritesError, textAlign: TextAlign.center),
              TextButton(onPressed: _refresh, child: const Text('Try again')),
            ]))))
        else if (_saved && items.isEmpty)
          SliverToBoxAdapter(child: Card(child: Padding(
            padding: const EdgeInsets.all(32), child: Center(child: Column(
              mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.favorite_border, size: 40), const SizedBox(height: 12),
                Text(browse.products.isEmpty ? 'No favorite components yet.' : 'No matching favorites.'),
                TextButton(onPressed: browse.products.isEmpty ? _showExplore : _clearFilters,
                  child: Text(browse.products.isEmpty ? 'Explore components' : 'Reset filters')),
              ],
            )))))
        else if (items.isEmpty && error == null)
          SliverToBoxAdapter(child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(child: Column(children: [
              const Icon(Icons.search_off, size: 40),
              const SizedBox(height: 12),
              Text(_priceError ?? 'No matching components.'),
              TextButton(onPressed: _clearFilters, child: const Text('Reset search and filters')),
            ]))))
        else if (items.isNotEmpty)
          SliverGrid(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _card(items[index], data),
              childCount: items.length,
              findChildIndexCallback: (key) {
                if (key is! ValueKey) return null;
                final index = items.indexWhere((item) => item['catalog_id'] == key.value);
                return index < 0 ? null : index;
              },
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols, mainAxisSpacing: gridGap, crossAxisSpacing: gridGap,
              mainAxisExtent: cardHeight,
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ];
      final explore = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (showSidebar) ...[
              SizedBox(width: sidebarWidth, child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: SingleChildScrollView(controller: _sidebarScroll,
                  primary: false, padding: const EdgeInsets.only(bottom: 20),
                  child: _sidebar(browse, validCategory, validSub, subs)),
              )),
              const SizedBox(width: sidebarGap),
            ],
            Expanded(child: EngiBackToTop(controller: _scroll, child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: Scrollbar(controller: _scroll, scrollbarOrientation: ScrollbarOrientation.right,
                thumbVisibility: desktop, child: CustomScrollView(
                controller: _scroll, primary: false,
                slivers: [for (final sliver in slivers)
                  SliverPadding(padding: EdgeInsets.only(right: horizontalInset), sliver: sliver)],
              )),
            ))),
          ]);
      return Padding(padding: EdgeInsets.fromLTRB(horizontalInset, inset, 0, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: EdgeInsets.only(right: horizontalInset), child: _marketHeader(data, desktop: desktop)),
          Expanded(child: IndexedStack(index: _mine ? 1 : 0, sizing: StackFit.expand, children: [
            TickerMode(enabled: !_mine, child: ExcludeFocus(excluding: _mine, child: explore)),
            if (_visitedListings)
              TickerMode(enabled: _mine, child: ExcludeFocus(excluding: !_mine, child: listings()))
            else const SizedBox.shrink(),
          ])),
        ]));
    });
  }

  Future<void> _contactSeller(String id) async {
    try {
      final contact = await authSession.authorizedRequest('GET', '/marketplace/$id/contact');
      if (!mounted) return;
      final number = contact['whatsappNumber'];
      if (number is! String || !RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(number)) {
        EngiNotice.show(context, 'The seller has not shared a WhatsApp number.');
        return;
      }
      final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: const Text('Contact via WhatsApp'),
        content: Text('Open WhatsApp to contact ${contact['sellerName']}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Open WhatsApp')),
        ],
      ));
      if (!mounted || confirmed != true) return;
      // Recheck the seller's current consent after confirmation.
      final latest = await authSession.authorizedRequest('GET', '/marketplace/$id/contact');
      if (!mounted) return;
      if (latest['whatsappNumber'] != number) {
        EngiNotice.show(context, 'Contact settings changed. Please try again.');
        return;
      }
      if (!await launchUrl(Uri.https('wa.me', '/${number.substring(1)}'), mode: LaunchMode.externalApplication)) {
        throw StateError('Could not open WhatsApp');
      }
    } on AuthApiException catch (e) {
      if (mounted) {
        EngiNotice.show(context, e.message, kind: EngiNoticeKind.error);
      }
    } catch (_) {
      if (mounted) {
        EngiNotice.show(context, 'Could not open WhatsApp.', kind: EngiNoticeKind.error);
      }
    }
  }

  Widget _productDetails(_Catalog data) {
    final p = _details!;
    final student = p['is_student_listing'] == true;
    final url = Uri.tryParse(p['supplier_product_url']?.toString() ?? '');
    final validLink = !student && url != null && url.scheme == 'https' &&
        url.host.isNotEmpty && url.userInfo.isEmpty;

    final related = relatedComponents(p, data.products);
    final recent = [for (final id in _recentViews) if (id != p['catalog_id'].toString())
      ...data.products.where((item) => item['catalog_id'].toString() == id)].take(3);
    final photos = p['listing_images'] is List<String> ? p['listing_images'] as List<String>
      : [if (p['image_url'] is String && (p['image_url'] as String).isNotEmpty) p['image_url'] as String];
    final datasheet = Uri.tryParse(p['datasheet_url']?.toString() ?? '');
    final validDatasheet = datasheet != null && datasheet.scheme == 'https' && datasheet.host.isNotEmpty && datasheet.userInfo.isEmpty;
    return EngiPageScroll(
      key: ValueKey('details-${p['catalog_id']}'),
      showBackToTop: true,
      child: EngiProductDetails(
        relatedCards: [
          for (final product in related) _card(product, data),
        ],
        recentCards: [for (final product in recent) _card(product, data)],
        favorite: widget.favorites == null ? null : FavoriteButton(store: widget.favorites!,
          productKey: student ? '${p['catalog_id']}' : 'catalog:${p['catalog_id']}'),
        specifications: (p['specifications'] as List?)?.whereType<String>().toList() ?? const [],
        onDatasheet: validDatasheet ? () async {
          try {
            if (!await launchUrl(datasheet, mode: LaunchMode.externalApplication)) throw StateError('Could not open datasheet');
          } catch (_) {
            if (mounted) EngiNotice.show(context, 'Could not open datasheet.', kind: EngiNoticeKind.error);
          }
        } : null,
        name: p['name']?.toString() ?? 'Component',
        category: student && p['category_id'] == null ? 'Student listing'
            : p['subcategory_id'] == null ? data.category(_id(p['category_id']))
            : '${data.category(_id(p['category_id']))} / '
              '${data.subcategory(_id(p['subcategory_id']))}',
        price: _price(p['price_nis']),
        description: p['description']?.toString() ?? '',
        supplier: p['supplier_name']?.toString() ?? '',
        image: photos.isNotEmpty ? ListingPhotoGallery(key: ValueKey(p['catalog_id']), urls: photos) : _productImage(p),
        hasImage: photos.isNotEmpty,
        isStudentListing: student,
        sellerAvatarUrl: p['seller_avatar_url'] as String?,
        isOwnListing: student && p['seller_id'] != null && p['seller_id'] == authSession.user?.id,
        onManageListing: () => _manageMyListings(),
        onSellerProfile: student && p['seller_id'] is String ? () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => PublicProfileScreen(userId: p['seller_id'] as String, favorites: widget.favorites,
             projectFavorites: widget.projectFavorites, onSavedChanged: widget.onProjectSavedChanged, onListing: (id) {
            if (!mounted) return;
            final match = data.products.where((item) => item['listing_id'] == id).firstOrNull;
            if (match != null) {
              _openDetails(match);
            } else {
              _refresh();
            }
          }))) : null,
        onContactSeller: student && p['listing_id'] is String ? () => _contactSeller(p['listing_id'] as String) : null,
        condition: p['item_condition']?.toString(),
        quantity: p['quantity_available']?.toString(),
        onSupplierLink: validLink ? () async {
          try {
            final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
            if (!opened) throw StateError('Could not open link');
          } catch (_) {
            if (mounted) {
              EngiNotice.show(context, 'Could not open supplier link.', kind: EngiNoticeKind.error);
            }
          }
        } : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Catalog>(future: _future,
      builder: (context, snapshot) {
        final cached = _cachedCatalog ?? snapshot.data;
        final data = cached ?? const _Catalog([], [], []);
        final refreshing = snapshot.connectionState != ConnectionState.done;
        final initialLoading = refreshing && cached == null;
        final error = snapshot.hasError ? snapshot.error : null;
        return Stack(fit: StackFit.expand, children: [
          Visibility(visible: _details == null, maintainState: true, child: Column(children: [
            Expanded(child: widget.favorites != null
              ? ListenableBuilder(listenable: widget.favorites!, builder: (_, _) => _grid(data, initialLoading: initialLoading, refreshing: refreshing, error: error))
              : _grid(data, initialLoading: initialLoading, refreshing: refreshing, error: error)),
          ])),
          if (_details != null) Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          EngiDetailsBreadcrumb(children: [
              TextButton.icon(onPressed: () => setState(() => _details = null),
                icon: const Icon(Icons.arrow_back), label: const Text('Back to marketplace')),
              if (_details!['category_id'] != null) ...[
                const Icon(Icons.chevron_right, size: 16),
                TextButton(onPressed: () {
                  final id = _id(_details!['category_id']);
                  _clearFilters(); _selectCategory(id); setState(() => _details = null);
                }, child: Text(data.category(_id(_details!['category_id'])))),
              ],
              if (_details!['subcategory_id'] != null) ...[
                const Icon(Icons.chevron_right, size: 16),
                TextButton(onPressed: () {
                  final id = _id(_details!['category_id']); final sub = _id(_details!['subcategory_id']);
                  _clearFilters(); _selectCategory(id); setState(() { _subcategoryId = sub; _details = null; });
                }, child: Text(data.subcategory(_id(_details!['subcategory_id'])))),
              ],
            ]),
          Expanded(child: _productDetails(data)),
        ]),
        ]);
      },
    );
  }
}

class _Catalog {
  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> subcategories;
  final List<Map<String, dynamic>> products;

  const _Catalog(this.categories, this.subcategories, this.products);

  String category(int id) => _lookup(categories, id);
  String subcategory(int id) => _lookup(subcategories, id);

  String _lookup(List<Map<String, dynamic>> rows, int id) {
    for (final row in rows) {
      if (row['id'].toString() == '$id') return row['name'].toString();
    }
    return 'Other';
  }
}
