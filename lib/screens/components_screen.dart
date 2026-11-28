import 'package:flutter/material.dart';
import '../services/auth_session.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../design_system/widgets/engi_product_details.dart';
import '../design_system/widgets/listing_photo_gallery.dart';
import '../design_system/widgets/engi_marketplace_storefront.dart';
import '../design_system/design_tokens.dart';
import '../utils/marketplace_sort.dart';
import '../utils/related_components.dart';
import 'marketplace_screen.dart';
import 'package:url_launcher/url_launcher.dart';


class ComponentsScreen extends StatefulWidget {
  const ComponentsScreen({super.key, this.initialSearch = '', this.initialComponentId, this.displayName, this.catalogRevision = 0});

  final int catalogRevision;
  final String? displayName;

  final String initialSearch;
  final String? initialComponentId;

  @override
  State<ComponentsScreen> createState() => _ComponentsScreenState();
}

class _ComponentsScreenState extends State<ComponentsScreen> {
  late Future<_Catalog> _future;
  final _searchController = TextEditingController();
  String _search = '';
  String _mode = 'all';
  bool _browse = false;
  String? _supplier;
  final _scroll = ScrollController();
  MarketplaceSort _sort = MarketplaceSort.newest;
  int? _categoryId;
  int? _subcategoryId;
  Map<String, dynamic>? _details;
  String? _pendingComponentId;

  @override
  void initState() {
    super.initState();
    _pendingComponentId = widget.initialComponentId;
    _search = widget.initialSearch.trim();
    _browse = _search.isNotEmpty;
    _searchController.text = _search;
    _future = _fetch();
  }

  @override
  void didUpdateWidget(covariant ComponentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.catalogRevision != widget.catalogRevision) {
      _pendingComponentId = _details?['catalog_id']?.toString() ?? _pendingComponentId;
      _details = null;
      _future = _fetch();
    }
  }

  @override
  void dispose() {
    _api.close();
    _searchController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // Component data is served ONLY by NestJS/PostgreSQL.
  final AuthApi _api = AuthApi();

  Future<List<Map<String, dynamic>>> _rows(String route) async {
    final payload = await _api.request('GET', route);
    final items = payload['items'];
    if (items is! List) {
      throw const FormatException('Invalid catalog response');
    }
    return items.map((value) => Map<String, dynamic>.from(value as Map)).toList();
  }

  Future<_Catalog> _fetch() async {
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
        'supplier_name': (p['seller'] as Map?)?['name'] ?? 'Student seller',
        'seller_id': (p['seller'] as Map?)?['id'],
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
    final requestedId = _pendingComponentId;
    if (mounted && requestedId != null) {
      _details = products.where((p) => p['catalog_id']?.toString() == requestedId).firstOrNull;
      _pendingComponentId = null;
    }
    return _Catalog(cats, subs, products);
  }

  void _refresh() => setState(() {
    _details = null;
    _future = _fetch();
  });

  Future<void> _manageMyListings({bool create = false}) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => MarketplaceScreen(openCreate: create),
    ));
    if (mounted) _refresh();
  }

  void _choose(String mode, {int? category, int? subcategory}) {
    setState(() {
      _browse = true;
      _supplier = null;
      _mode = mode;
      _categoryId = category;
      _subcategoryId = subcategory;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _overview() {
    setState(() {
      _browse = false;
      _mode = 'all';
      _categoryId = null;
      _subcategoryId = null;
      _supplier = null;
      _search = '';
      _searchController.clear();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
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
      // TechnoLab does not send CORS headers; use an HTML image element
      // directly instead of first attempting a blocked byte request.
      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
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

  List<Map<String, dynamic>> _filtered(_Catalog data) {
    final query = _search.trim().toLowerCase();
    final matches = data.products.where((p) {
      if (_supplier != null && p['supplier_name']?.toString().trim() != _supplier) return false;
      if (_mode == 'featured' && p['featured'] != true) return false;
      if (_mode == 'student' && p['is_student_listing'] != true) return false;
      if ((_categoryId != null && _id(p['category_id']) != _categoryId) ||
          (_subcategoryId != null && _id(p['subcategory_id']) != _subcategoryId)) {
        return false;
      }
      return query.isEmpty || [
        p['name'], p['supplier_name'], p['description'],
        data.category(_id(p['category_id'])),
        data.subcategory(_id(p['subcategory_id'])),
      ].join(' ').toLowerCase().contains(query);
    });
    return sortMarketplace(matches, _sort);
  }

  String _heading(_Catalog data) {
    if (_supplier != null) return _supplier!;
    if (_mode == 'featured') return 'Featured components';
    if (_mode == 'student') return 'Student listings';
    if (_mode == 'all') return 'All products';
    if (_subcategoryId != null) return data.subcategory(_subcategoryId!);
    return data.category(_categoryId ?? -1);
  }

  Widget _card(Map<String, dynamic> product, _Catalog data, {bool horizontal = false}) => EngiProductCard(
    key: ValueKey(product['catalog_id']),
    name: '${product['name']}',
    category: product['is_student_listing'] == true && product['category_id'] == null
        ? 'Student listing' : data.category(_id(product['category_id'])),
    supplier: product['is_student_listing'] == true
        ? '${product['supplier_name']} · ${product['item_condition']}'
        : product['supplier_name']?.toString() ?? '',
    price: product['price_nis'],
    imageUrl: product['image_url']?.toString(),
    reserveTitleSpace: true,
    horizontal: horizontal,
    marketplace: true,
    onDetails: () => setState(() => _details = product),
  );

  Widget _filterField<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label, isDense: true,
        filled: true, fillColor: const Color(0xFFFFFBF3),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _marketHeader(_Catalog data) {
    final name = widget.displayName?.trim() ?? '';
    final search = TextField(
      controller: _searchController,
      onChanged: (v) => setState(() {
        _search = v;
        if (v.trim().isNotEmpty) _browse = true;
      }),
      decoration: InputDecoration(
        filled: true, fillColor: const Color(0xFFFFFBF3),
        prefixIcon: const Icon(Icons.search),
        hintText: 'Search components, suppliers, or categories...',
        suffixIcon: _search.isEmpty ? null : IconButton(
          tooltip: 'Clear search', icon: const Icon(Icons.close),
          onPressed: () => setState(() {
            _searchController.clear();
            _search = '';
          }),
        ),
      ),
    );
    final actions = Wrap(spacing: 8, runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center, children: [
        OutlinedButton.icon(
          onPressed: () => _manageMyListings(),
          icon: const Icon(Icons.inventory_2_outlined, size: 18),
          label: const Text('My listings')),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: EngiColors.accent,
            foregroundColor: EngiColors.accentInk),
          onPressed: () => _manageMyListings(create: true),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Sell a component')),
        IconButton(tooltip: 'Refresh marketplace',
          onPressed: _refresh, icon: const Icon(Icons.refresh)),
      ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text('Marketplace', style: Theme.of(context).textTheme.headlineMedium?.copyWith(
          fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: EngiColors.primary))),
        if (name.isNotEmpty && MediaQuery.sizeOf(context).width >= 900)
          Expanded(child: Text('Welcome, ${name.split(RegExp(r'\s+')).first}',
            maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right,
            style: Theme.of(context).textTheme.titleSmall)),
      ]),
      const SizedBox(height: 10),
      LayoutBuilder(builder: (context, area) => area.maxWidth >= 800
        ? Row(children: [Expanded(child: search), const SizedBox(width: 16), actions])
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [search, const SizedBox(height: 10), actions])),
      const SizedBox(height: 12),
      if (_browse) ...[
        Align(alignment: Alignment.centerLeft, child: TextButton.icon(
          onPressed: _overview, icon: const Icon(Icons.arrow_back),
          label: const Text('Marketplace overview'))),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final tab in [
            ('all', 'All products', data.products.length),
            ('featured', 'Featured', data.products.where((p) => p['featured'] == true).length),
            ('student', 'Student listings', data.products.where((p) => p['is_student_listing'] == true).length),
          ])
            ChoiceChip(label: Text('${tab.$2}  ${tab.$3}'),
              selected: _mode == tab.$1 && _supplier == null,
              onSelected: (_) => _choose(tab.$1)),
        ]),
        const SizedBox(height: 16),
      ],
    ]);
  }

  Widget _grid(_Catalog data) {
    final items = _filtered(data);
    final validCategory = data.categories.any((c) => _id(c['id']) == _categoryId)
        ? _categoryId : null;
    final subs = data.subcategories.where((c) =>
      _id(c['category_id']) == validCategory).toList();
    final validSub = subs.any((c) => _id(c['id']) == _subcategoryId)
        ? _subcategoryId : null;
    return LayoutBuilder(builder: (context, size) {
      // Keep the scroll viewport full width, with centered content inside
      // its slivers so the scrollbar never overlaps the product cards.
      final inset = EngiContent.insetFor(size.maxWidth);
      final horizontalInset = ((size.maxWidth - EngiContent.maxWidth) / 2)
          .clamp(inset, size.maxWidth / 2).toDouble();
      final contentWidth = size.maxWidth - 2 * horizontalInset;
      final mobile = contentWidth < 440;
      final cols = contentWidth >= 1050 ? 4
          : contentWidth >= 720 ? 3 : 2;
      final cardWidth = (contentWidth - (cols - 1) * 16) / cols;
      final textTheme = Theme.of(context).textTheme;
      final slivers = <Widget>[
        SliverToBoxAdapter(child: _marketHeader(data)),
        if (!_browse)
          SliverToBoxAdapter(child: EngiMarketplaceStorefront(
            categories: data.categories, products: data.products,
            onBrowse: () => _choose('all'),
            onStudents: () => _choose('student'),
            onCategory: (id) => _choose('category', category: _id(id)),
            onSupplier: (name) {
              _choose('all');
              setState(() => _supplier = name);
            },
            productBuilder: (product, horizontal) => _card(product, data, horizontal: horizontal),
          ))
        else ...[
        SliverToBoxAdapter(child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(builder: (context, area) {
              final fieldWidth = area.maxWidth < 540
                  ? area.maxWidth : (area.maxWidth - 24) / 3;
              return Wrap(
                spacing: 12, runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(width: fieldWidth, child: _filterField<int>(
                    label: 'Category',
                    value: validCategory ?? -1,
                    items: [
                      const DropdownMenuItem(value: -1, child: Text('All categories')),
                      for (final cat in data.categories)
                        DropdownMenuItem(value: _id(cat['id']), child: Text(
                          cat['name'].toString(), overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (value) => _choose(
                      _mode == 'student' || _mode == 'featured' ? _mode
                        : value == null || value == -1 ? 'all' : 'category',
                      category: value == -1 ? null : value),
                  )),
                  if (validCategory != null && subs.isNotEmpty)
                    SizedBox(width: fieldWidth, child: _filterField<int>(
                      label: 'Subcategory',
                      value: validSub ?? -1,
                      items: [
                        const DropdownMenuItem(value: -1, child: Text('All subcategories')),
                        for (final sub in subs)
                          DropdownMenuItem(value: _id(sub['id']), child: Text(
                            sub['name'].toString(), overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (value) => _choose(_mode, category: validCategory,
                        subcategory: value == -1 ? null : value),
                    )),
                  SizedBox(width: fieldWidth, child: _filterField<MarketplaceSort>(
                    label: 'Sort by',
                    value: _sort,
                    items: [
                      for (final order in MarketplaceSort.values)
                        DropdownMenuItem(value: order, child: Text(
                          order.label, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _sort = value);
                    },
                  )),
                ],
              );
            }),
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: Text(_heading(data),
                style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
              Text('${items.length} items', style: textTheme.bodySmall),
              if (_mode != 'all' || _search.isNotEmpty || _supplier != null)
                TextButton(
                  onPressed: () {
                    _choose('all');
                    setState(() { _search = ''; _searchController.clear(); });
                  },
                  child: const Text('Clear'),
                ),
            ]),
            const SizedBox(height: 14),
          ],
        )),
        if (items.isEmpty)
          const SliverToBoxAdapter(child: Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: Text('No matching components.'))))
        else if (mobile)
          SliverList(delegate: SliverChildBuilderDelegate(
            (context, index) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _card(items[index], data, horizontal: true)),
            childCount: items.length,
          ))
        else
          SliverGrid(
            key: ValueKey('grid-${_mode}_${_categoryId}_${_subcategoryId}_${_sort.name}_$_search'),
            delegate: SliverChildBuilderDelegate(
              (context, index) => _card(items[index], data),
              childCount: items.length,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              mainAxisExtent: cardWidth < 214 ? 320 : 300,
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ];
      return ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: Scrollbar(
          controller: _scroll,
          scrollbarOrientation: ScrollbarOrientation.right,
          child: CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverToBoxAdapter(child: SizedBox(height: inset)),
              for (final sliver in slivers)
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: horizontalInset),
                  sliver: sliver,
                ),
              SliverToBoxAdapter(child: SizedBox(height: inset)),
            ],
          ),
        ),
      );
    });
  }

  Future<void> _contactSeller(String id) async {
    try {
      final contact = await authSession.authorizedRequest('GET', '/marketplace/$id/contact');
      if (!mounted) return;
      final number = contact['whatsappNumber'];
      if (number is! String || !RegExp(r'^\+[1-9]\d{7,14}
    final p = _details!;
    final student = p['is_student_listing'] == true;
    final url = Uri.tryParse(p['supplier_product_url']?.toString() ?? '');
    final validLink = !student && url != null && url.scheme == 'https' &&
        url.host.isNotEmpty && url.userInfo.isEmpty;

    final related = relatedComponents(p, data.products);
    return SingleChildScrollView(
      key: ValueKey('details-${p['catalog_id']}'),
      primary: false,
      padding: const EdgeInsets.only(top: 12, bottom: 24),
      child: EngiProductDetails(
        relatedCards: [
          for (final product in related) _card(product, data, horizontal: true),
        ],
        name: p['name']?.toString() ?? 'Component',
        category: student && p['category_id'] == null ? 'Student listing'
            : p['subcategory_id'] == null ? data.category(_id(p['category_id']))
            : '${data.category(_id(p['category_id']))} / '
              '${data.subcategory(_id(p['subcategory_id']))}',
        price: _price(p['price_nis']),
        description: p['description']?.toString() ?? '',
        supplier: p['supplier_name']?.toString() ?? '',
        image: p['listing_images'] is List<String> &&
            (p['listing_images'] as List<String>).isNotEmpty
          ? ListingPhotoGallery(key: ValueKey(p['catalog_id']), urls: p['listing_images'] as List<String>)
          : _productImage(p),
        hasImage: p['image_url']?.toString().isNotEmpty == true,
        isStudentListing: student,
        isOwnListing: student && p['seller_id'] != null && p['seller_id'] == authSession.user?.id,
        onManageListing: () => _manageMyListings(),
        onContactSeller: student && p['listing_id'] is String ? () => _contactSeller(p['listing_id'] as String) : null,
        condition: p['item_condition']?.toString(),
        quantity: p['quantity_available']?.toString(),
        onSupplierLink: validLink ? () async {
          try {
            final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
            if (!opened) throw StateError('Could not open link');
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Could not open supplier link.')));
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
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Marketplace')),
            body: Center(child: Column(mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Failed to load catalog'),
                const SizedBox(height: 12),
                SelectableText('${snapshot.error}', textAlign: TextAlign.center),
                TextButton(onPressed: _refresh, child: const Text('Try Again')),
              ])),
          );
        }
        final data = snapshot.data!;
        if (_details == null) return _grid(data);
        return LayoutBuilder(builder: (context, size) {
          return Center(child: Padding(
            padding: EdgeInsets.all(EngiContent.insetFor(size.maxWidth)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: EngiContent.maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _details = null),
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Back to marketplace'),
                    ),
                  ),
                  Expanded(child: _productDetails(data)),
                ],
              ),
            ),
          ));
        });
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
).hasMatch(number)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The seller has not shared a WhatsApp number.')));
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
      if (!await launchUrl(Uri.https('wa.me', '/${number.substring(1)}'), mode: LaunchMode.externalApplication)) {
        throw StateError('Could not open WhatsApp');
      }
    } on AuthApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open WhatsApp.')));
    }
  }

  Widget _productDetails(_Catalog data) {
    final p = _details!;
    final student = p['is_student_listing'] == true;
    final url = Uri.tryParse(p['supplier_product_url']?.toString() ?? '');
    final validLink = !student && url != null && url.scheme == 'https' &&
        url.host.isNotEmpty && url.userInfo.isEmpty;

    final related = relatedComponents(p, data.products);
    return SingleChildScrollView(
      key: ValueKey('details-${p['catalog_id']}'),
      primary: false,
      padding: const EdgeInsets.only(top: 12, bottom: 24),
      child: EngiProductDetails(
        relatedCards: [
          for (final product in related) _card(product, data, horizontal: true),
        ],
        name: p['name']?.toString() ?? 'Component',
        category: student && p['category_id'] == null ? 'Student listing'
            : p['subcategory_id'] == null ? data.category(_id(p['category_id']))
            : '${data.category(_id(p['category_id']))} / '
              '${data.subcategory(_id(p['subcategory_id']))}',
        price: _price(p['price_nis']),
        description: p['description']?.toString() ?? '',
        supplier: p['supplier_name']?.toString() ?? '',
        image: p['listing_images'] is List<String> &&
            (p['listing_images'] as List<String>).isNotEmpty
          ? ListingPhotoGallery(key: ValueKey(p['catalog_id']), urls: p['listing_images'] as List<String>)
          : _productImage(p),
        hasImage: p['image_url']?.toString().isNotEmpty == true,
        isStudentListing: student,
        condition: p['item_condition']?.toString(),
        quantity: p['quantity_available']?.toString(),
        onSupplierLink: validLink ? () async {
          try {
            final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
            if (!opened) throw StateError('Could not open link');
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Could not open supplier link.')));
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
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Marketplace')),
            body: Center(child: Column(mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Failed to load catalog'),
                const SizedBox(height: 12),
                SelectableText('${snapshot.error}', textAlign: TextAlign.center),
                TextButton(onPressed: _refresh, child: const Text('Try Again')),
              ])),
          );
        }
        final data = snapshot.data!;
        if (_details == null) return _grid(data);
        return LayoutBuilder(builder: (context, size) {
          return Center(child: Padding(
            padding: EdgeInsets.all(EngiContent.insetFor(size.maxWidth)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: EngiContent.maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _details = null),
                      icon: const Icon(Icons.arrow_back),
                      label: const Text('Back to marketplace'),
                    ),
                  ),
                  Expanded(child: _productDetails(data)),
                ],
              ),
            ),
          ));
        });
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
