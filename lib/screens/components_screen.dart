import 'package:flutter/material.dart';
import '../services/auth_session.dart';
import 'marketplace_screen.dart';
import 'package:url_launcher/url_launcher.dart';


class ComponentsScreen extends StatefulWidget {
  const ComponentsScreen({super.key, this.initialSearch = ''});

  final String initialSearch;

  @override
  State<ComponentsScreen> createState() => _ComponentsScreenState();
}

class _ComponentsScreenState extends State<ComponentsScreen> {
  late Future<_Catalog> _future;
  final _searchController = TextEditingController();
  String _search = '';
  String _mode = 'all';
  int? _categoryId;
  int? _subcategoryId;
  Map<String, dynamic>? _details;

  @override
  void initState() {
    super.initState();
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
        'is_student_listing': true,
        'item_condition': p['itemCondition'],
        'quantity_available': p['quantityAvailable'],
      });
    }
    products.sort((a, b) => '${a['name']}'.compareTo('${b['name']}'));
    return _Catalog(cats, subs, products);
  }

  void _refresh() => setState(() {
    _details = null;
    _future = _fetch();
  });

  Future<void> _manageMyListings() async {
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => const MarketplaceScreen(),
    ));
    if (mounted) _refresh();
  }

  void _choose(String mode, {int? category, int? subcategory,
      bool closeDrawer = false}) {
    setState(() {
      _mode = mode;
      _categoryId = category;
      _subcategoryId = subcategory;
      _search = '';
      _searchController.clear();
    });
    if (closeDrawer) Navigator.of(context).pop();
  }

  static int _id(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? -1;

  String _price(dynamic value) {
    final n = double.tryParse('$value');
    if (n == null) return 'Price unavailable';
    return '₪${n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2)}';
  }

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
        padding: EdgeInsets.fromLTRB(indented ? 28 : 10, 2, 10, 2),
        child: ListTile(
          dense: true,
          selected: active,
          selectedTileColor: colors.primaryContainer,
          selectedColor: colors.onPrimaryContainer,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          leading: icon == null ? null : Icon(icon, size: 19),
          title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: count == null ? null : Text('$count',
            style: TextStyle(color: active ? colors.onPrimaryContainer : colors.onSurfaceVariant)),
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
            child: Text('BROWSE PRODUCTS', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          entry('Featured', _mode == 'featured',
            () => _choose('featured', closeDrawer: closeDrawer),
            icon: Icons.star_outline,
            count: data.products.where((p) => p['featured'] == true).length),
          entry('All Products', _mode == 'all',
            () => _choose('all', closeDrawer: closeDrawer),
            icon: Icons.grid_view,
            count: data.products.length),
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
    if (query.isNotEmpty) {
      return data.products.where((p) => [
        p['name'], p['supplier_name'], p['description'],
        data.category(_id(p['category_id'])),
        data.subcategory(_id(p['subcategory_id'])),
      ].join(' ').toLowerCase().contains(query)).toList();
    }
    if (_mode == 'featured') {
      return data.products.where((p) => p['featured'] == true).toList();
    }
    if (_mode == 'category') {
      return data.products.where((p) =>
        _id(p['category_id']) == _categoryId &&
        (_subcategoryId == null ||
            _id(p['subcategory_id']) == _subcategoryId)).toList();
    }
    return data.products;
  }

  String _heading(_Catalog data) {
    if (_search.trim().isNotEmpty) return 'Search Results';
    if (_mode == 'featured') return 'Featured Components';
    if (_mode == 'all') return 'All Products';
    if (_subcategoryId != null) return data.subcategory(_subcategoryId!);
    return data.category(_categoryId ?? -1);
  }

  Widget _card(Map<String, dynamic> product, _Catalog data) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: ValueKey(product['catalog_id']),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        onTap: () => setState(() => _details = product),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: _productImage(product)),
            Expanded(flex: 2, child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${product['name']}', maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 5),
                  Text(
                    product['is_student_listing'] == true
                        ? 'Student seller · ${product['item_condition']}'
                        : 'Supplier: ${product['supplier_name']}',
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall),
                  const Spacer(),
                  Text(_price(product['price_nis']),
                    style: TextStyle(color: scheme.primary,
                      fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }

  Widget _grid(_Catalog data) {
    final items = _filtered(data);
    return LayoutBuilder(builder: (context, size) {
      final cols = size.maxWidth >= 940 ? 4
          : size.maxWidth >= 620 ? 3 : size.maxWidth >= 350 ? 2 : 1;
      return CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
          sliver: SliverToBoxAdapter(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              
              TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _search = v),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Search components from students and suppliers...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  suffixIcon: _search.isEmpty ? null : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() {
                      _searchController.clear();
                      _search = '';
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(children: [
                Expanded(child: Text(_heading(data),
                  style: Theme.of(context).textTheme.titleLarge)),
                Text('${items.length} items'),
              ]),
              if (_mode == 'featured' && _search.isEmpty)
                TextButton(onPressed: () => _choose('all'),
                  child: const Text('View all products')),
            ],
          )),
        ),
        if (items.isEmpty)
          const SliverFillRemaining(hasScrollBody: false,
            child: Center(child: Text('No matching components.')))
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            sliver: SliverGrid(
              // Recreate image views when switching between catalog groups.
              key: ValueKey('grid-${_mode}_${_categoryId}_$_subcategoryId'),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _card(items[index], data),
                childCount: items.length,
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                mainAxisExtent: 260,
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
        Text('${data.category(_id(p['category_id']))} / '
          '${data.subcategory(_id(p['subcategory_id']))}',
          style: TextStyle(color: theme.colorScheme.primary)),
        const SizedBox(height: 14),
        Text('${p['name']}', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 12),
        Text(_price(p['price_nis']), style: theme.textTheme.headlineMedium
          ?.copyWith(fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary)),
        const SizedBox(height: 28),
        Text('Description', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Text('${p['description']}'.trim().isEmpty
          ? 'Description not available yet.' : '${p['description']}'),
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
          const Text('This product is listed for reference. Purchase directly from TechnoLab.'),
          const SizedBox(height: 12),
          if (Uri.tryParse('${p['supplier_product_url']}')?.isScheme('https') == true)
            OutlinedButton.icon(
              onPressed: () async {
                final url = Uri.parse('${p['supplier_product_url']}');
                await launchUrl(url, mode: LaunchMode.externalApplication);
              },
              icon: const Icon(Icons.open_in_new),
              label: const Text('View at TechnoLab'),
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
              Expanded(child: info)]);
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
          return Scaffold(
            appBar: AppBar(
              leading: _details == null ? null : IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _details = null)),
              title: Text(_details == null ? 'Marketplace' : 'Details'),
              actions: [
                if (_details == null)
                  IconButton(
                    onPressed: _manageMyListings,
                    tooltip: 'Sell / My listings',
                    icon: const Icon(Icons.inventory_2_outlined),
                  ),
                if (_details == null)
                  IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
              ],
            ),
            drawer: !desktop && _details == null
              ? Drawer(child: _sidebar(data, closeDrawer: true)) : null,
            body: _details != null ? _productDetails(data) : Row(children: [
              if (desktop) ...[
                SizedBox(width: 260,
                  child: _sidebar(data, closeDrawer: false)),
                const VerticalDivider(width: 1),
              ],
              Expanded(child: _grid(data)),
            ]),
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
