import 'package:flutter/material.dart';
import '../services/auth_session.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../design_system/design_tokens.dart';
import '../utils/marketplace_sort.dart';
import 'marketplace_screen.dart';
import 'package:url_launcher/url_launcher.dart';


class ComponentsScreen extends StatefulWidget {
  const ComponentsScreen({super.key, this.initialSearch = '', this.initialComponentId});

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
    _searchController.text = _search;
    _future = _fetch();
  }

  @override
  void dispose() {
    _api.close();
    _searchController.dispose();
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
      products.add(<String, dynamic>{
        'catalog_id': 'listing:${p['id']}',
        'name': p['title'],
        'category_id': null,
        'subcategory_id': null,
        'price_nis': p['priceIls'],
        'image_url': null,
        'description': p['description'],
        'supplier_name': 'Student seller',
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

  void _choose(String mode, {int? category, int? subcategory,
      bool closeDrawer = false}) {
    setState(() {
      _mode = mode;
      _categoryId = category;
      _subcategoryId = subcategory;

    });
    if (closeDrawer) Navigator.of(context).pop();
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
    // Student listing images are implemented in a later Storage phase.
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      alignment: Alignment.center,
      child: const Icon(Icons.precision_manufacturing_outlined, size: 54),
    );
  }

  Widget _sidebar(_Catalog data, {required bool closeDrawer}) {
    final colors = Theme.of(context).colorScheme;
    Widget entry(String name, bool active, VoidCallback action,
        {int? count, bool indented = false, IconData? icon}) {
      return Padding(
        padding: EdgeInsets.fromLTRB(indented ? 16 : 4, 1, 4, 1),
        child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          selected: active,
          selectedTileColor: EngiColors.primary,
          selectedColor: EngiColors.canvas,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          leading: icon == null ? null : Icon(icon, size: 19),
          title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: count == null ? null : Text('$count',
            style: TextStyle(color: active ? EngiColors.canvas : colors.onSurfaceVariant)),
          onTap: action,
        ),
      );
    }

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 14),
        children: [
          const Padding(
            padding: EdgeInsets.all(18),
            child: Text('Categories', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
          entry('Featured', _mode == 'featured',
            () => _choose('featured', closeDrawer: closeDrawer),
            icon: Icons.star_outline,
            count: data.products.where((p) => p['featured'] == true).length),
          entry('All Products', _mode == 'all',
            () => _choose('all', closeDrawer: closeDrawer),
            icon: Icons.grid_view,
            count: data.products.length),
          entry('Student listings', _mode == 'student',
            () => _choose('student', closeDrawer: closeDrawer),
            icon: Icons.person_outline,
            count: data.products.where((p) => p['is_student_listing'] == true).length),
          const Divider(),
          for (final cat in data.categories) ...[
            entry(cat['name'].toString(),
              _mode == 'category' && _categoryId == _id(cat['id']) &&
                  _subcategoryId == null,
              () => _choose('category', category: _id(cat['id']),
                  closeDrawer: closeDrawer),
              icon: Icons.folder_outlined,
              count: data.products.where((p) =>
                  _id(p['category_id']) == _id(cat['id'])).length),
            if (_categoryId == _id(cat['id']))
              for (final sub in data.subcategories.where((s) =>
                  _id(s['category_id']) == _id(cat['id'])))
                entry(sub['name'].toString(),
                  _subcategoryId == _id(sub['id']),
                  () => _choose('category', category: _id(cat['id']),
                      subcategory: _id(sub['id']), closeDrawer: closeDrawer),
                  indented: true,
                  count: data.products.where((p) =>
                      _id(p['subcategory_id']) == _id(sub['id'])).length),
          ],
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _filtered(_Catalog data) {
    final query = _search.trim().toLowerCase();
    final matches = data.products.where((p) {
      if (_mode == 'featured' && p['featured'] != true) return false;
      if (_mode == 'student' && p['is_student_listing'] != true) return false;
      if (_mode == 'category' &&
          (_id(p['category_id']) != _categoryId ||
          (_subcategoryId != null && _id(p['subcategory_id']) != _subcategoryId))) {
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
    if (_mode == 'featured') return 'Featured components';
    if (_mode == 'student') return 'Student listings';
    if (_mode == 'all') return 'All products';
    if (_subcategoryId != null) return data.subcategory(_subcategoryId!);
    return data.category(_categoryId ?? -1);
  }

  Widget _card(Map<String, dynamic> product, _Catalog data) => EngiProductCard(
    key: ValueKey(product['catalog_id']),
    name: '${product['name']}',
    category: product['is_student_listing'] == true
        ? 'Student listing' : data.category(_id(product['category_id'])),
    supplier: product['is_student_listing'] == true
        ? 'Student seller · ${product['item_condition']}'
        : product['supplier_name']?.toString() ?? '',
    price: product['price_nis'],
    imageUrl: product['image_url']?.toString(),
    reserveTitleSpace: true,
    onDetails: () => setState(() => _details = product),
  );

  Widget _grid(_Catalog data, {required bool desktop}) {
    final items = _filtered(data);
    return LayoutBuilder(builder: (context, size) {
      final cols = size.maxWidth >= 1000 ? 4
          : size.maxWidth >= 680 ? 3 : size.maxWidth >= 420 ? 2 : 1;
      final cardWidth = (size.maxWidth - (cols - 1) * 14) / cols;
      final textTheme = Theme.of(context).textTheme;
      return CustomScrollView(slivers: [
        SliverToBoxAdapter(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _search = v),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Search components...',
                suffixIcon: _search.isEmpty ? null : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _searchController.clear();
                    _search = '';
                  }),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12, runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_heading(data), style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700)),
                    Text('${items.length} items', style: textTheme.bodySmall),
                  ],
                ),
                if (!desktop)
                  OutlinedButton.icon(
                    onPressed: () => Scaffold.of(context).openDrawer(),
                    icon: const Icon(Icons.tune, size: 18),
                    label: const Text('Categories'),
                  ),
                DropdownButton<MarketplaceSort>(
                  value: _sort,
                  onChanged: (value) {
                    if (value != null) setState(() => _sort = value);
                  },
                  items: [
                    for (final order in MarketplaceSort.values)
                      DropdownMenuItem(value: order, child: Text(order.label)),
                  ],
                ),
                if (_mode != 'all' || _search.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      _choose('all');
                      setState(() { _search = ''; _searchController.clear(); });
                    },
                    child: const Text('Clear filters'),
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],
        )),
        if (items.isEmpty)
          const SliverFillRemaining(hasScrollBody: false,
            child: Center(child: Text('No matching components.')))
        else
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 24),
            sliver: SliverGrid(
              key: ValueKey('grid-${_mode}_${_categoryId}_${_subcategoryId}_${_sort.name}_$_search'),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _card(items[index], data),
                childCount: items.length,
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                mainAxisExtent: cardWidth < 214 ? 350 : 320,
              ),
            ),
          ),
      ]);
    });
  }

  Widget _productDetails(_Catalog data) {
    final p = _details!;
    final theme = Theme.of(context);
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(p['is_student_listing'] == true ? 'Student listing' : '${data.category(_id(p['category_id']))} / '
          '${data.subcategory(_id(p['subcategory_id']))}',
          style: TextStyle(color: theme.colorScheme.primary)),
        const SizedBox(height: 14),
        Text('${p['name']}', style: theme.textTheme.headlineSmall?.copyWith(
          fontFamily: 'EngiSerif', fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Text(_price(p['price_nis']), style: theme.textTheme.headlineMedium
          ?.copyWith(fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary)),
        const SizedBox(height: 28),
        Text('Description', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Text((p['description']?.toString() ?? '').trim().isEmpty
          ? 'Description not available yet.' : p['description'].toString()),
        const SizedBox(height: 24),
        Text('Supplier: ${p['supplier_name']}',
          style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (p['is_student_listing'] == true) ...[
          Text('Condition: ${p['item_condition']}'),
          Text('Available quantity: ${p['quantity_available']}'),
          const SizedBox(height: 12),
          const Text('Contact options for student sellers are coming soon.'),
        ] else ...[
          const Text('This product is listed for reference. Purchase directly from the supplier.'),
          const SizedBox(height: 12),
          if (Uri.tryParse('${p['supplier_product_url']}')?.isScheme('https') == true)
            OutlinedButton.icon(
              onPressed: () async {
                final url = Uri.parse('${p['supplier_product_url']}');
                try {
                  final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
                  if (!opened) throw StateError('Could not open link');
                } catch (_) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Could not open supplier link.')));
                  }
                }
              },
              icon: const Icon(Icons.open_in_new),
              label: const Text('View supplier product'),
            )
          else
            const Text('Supplier product link unavailable.'),
          const SizedBox(height: 16),
          const Text('Engineering specifications are pending verification.'),
        ],
      ],
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 950),
        child: LayoutBuilder(builder: (context, size) {
          final image = SizedBox(height: 320,
            child: ClipRRect(borderRadius: BorderRadius.circular(14),
              child: _productImage(p)));
          if (size.maxWidth < 650) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [image, const SizedBox(height: 24), info]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(child: image), const SizedBox(width: 26),
              Expanded(child: Card(child: Padding(
                padding: const EdgeInsets.all(24), child: info)))]);
        }),
      )),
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
        return LayoutBuilder(builder: (context, size) {
          final desktop = size.maxWidth >= 850;
          final theme = Theme.of(context);
          return Scaffold(
            drawer: !desktop && _details == null
                ? Drawer(child: Material(
                    color: theme.colorScheme.surface,
                    child: _sidebar(data, closeDrawer: true))) : null,
            body: Center(child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: EngiContent.maxWidth),
              child: Padding(
                padding: EdgeInsets.all(EngiContent.insetFor(size.maxWidth)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_details != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => setState(() => _details = null),
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('Back to marketplace'),
                        ),
                      )
                    else ...[
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 16, runSpacing: 12,
                        children: [
                          Text('Marketplace', style: theme.textTheme.headlineMedium?.copyWith(
                            fontFamily: 'EngiSerif', fontWeight: FontWeight.w700)),
                          Wrap(spacing: 8, runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _manageMyListings(),
                                icon: const Icon(Icons.inventory_2_outlined, size: 18),
                                label: const Text('My listings'),
                              ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: EngiColors.accent,
                                  foregroundColor: EngiColors.accentInk),
                                onPressed: () => _manageMyListings(create: true),
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('Sell a component'),
                              ),
                              IconButton(tooltip: 'Refresh marketplace',
                                onPressed: _refresh, icon: const Icon(Icons.refresh)),
                            ]),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Find components from suppliers and the engineering community.',
                        style: theme.textTheme.bodyMedium),
                      const SizedBox(height: 20),
                    ],
                    Expanded(child: _details != null ? _productDetails(data) :
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (desktop) ...[
                          SizedBox(width: 218, child: Card(
                            margin: EdgeInsets.zero,
                            child: _sidebar(data, closeDrawer: false))),
                          const SizedBox(width: 18),
                        ],
                        Expanded(child: _grid(data, desktop: desktop)),
                      ])),
                  ],
                ),
              ),
            )),
          );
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
