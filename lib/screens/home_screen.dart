import 'package:flutter/material.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../design_system/widgets/engi_latest_project.dart';
import '../design_system/widgets/engi_home_ai_tools.dart';
import 'ai_tools_screen.dart';
import '../utils/latest_components.dart';
import '../services/auth_session.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onNavigate, required this.onProductDetails, required this.onAiTool});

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

  Future<List<Map<String, dynamic>>> _loadCatalog() async {
    final responses = await Future.wait([
      _api.request('GET', '/catalog/components'),
      _api.request('GET', '/catalog/categories'),
    ]);
    final rows = responses[0]['items'];
    final categories = responses[1]['items'];
    if (rows is! List || categories is! List) {
      throw const FormatException('Invalid catalog');
    }
    final names = <String, String>{
      for (final category in categories.whereType<Map>())
        '${category['id']}': '${category['name']}',
    };
    return rows.whereType<Map>().map((row) => <String, dynamic>{
      ...Map<String, dynamic>.from(row),
      'categoryName': names['${row['categoryId']}'] ?? 'Other',
    }).toList();
  }

  Widget _image(Map<String, dynamic>? product, {double height = 140}) {
    final url = _api.resolveCatalogImage(product?['imageUrl']);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: url == null
          ? const Center(child: Icon(Icons.memory_outlined, size: 64))
          : Image.network(
              url,
              fit: BoxFit.contain,
              webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
              errorBuilder: (_, _, _) => const Center(
                child: Icon(Icons.memory_outlined, size: 64),
              ),
            ),
    );
  }

  Widget _hero(BuildContext context, Map<String, dynamic>? product) {
    final theme = Theme.of(context);
    final intro = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Build, share,\nand collaborate.',
          style: theme.textTheme.headlineLarge?.copyWith(
            fontFamily: 'EngiSerif', fontFamilyFallback: const ['Georgia', 'serif'], fontWeight: FontWeight.w700,
            color: theme.colorScheme.primary, height: 1.12,
          )),
        const SizedBox(height: 14),
        Text('Find electronic components and explore engineering projects.',
          style: theme.textTheme.bodyLarge?.copyWith(height: 1.5)),
        const SizedBox(height: 20),
        Wrap(
          spacing: 10, runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: () => widget.onNavigate(2),
              style: FilledButton.styleFrom(
                backgroundColor: EngiColors.accent,
                foregroundColor: EngiColors.accentInk,
              ),
              icon: const Icon(Icons.storefront_outlined, size: 18),
              label: const Text('Explore marketplace'),
            ),
            OutlinedButton(
              onPressed: () => widget.onNavigate(1),
              child: const Text('Browse projects'),
            ),
          ],
        ),
      ],
    );
    return Card(
      child: LayoutBuilder(builder: (context, area) {
        final wide = area.maxWidth >= 650;
        final visual = AspectRatio(
          aspectRatio: 16 / 9,
          child: Image.asset(
            'assets/brand/workbench.webp',
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => ColoredBox(
              color: EngiColors.surface,
              child: _image(product, height: 175),
            ),
          ),
        );
        final blendedVisual = wide
            ? ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [Colors.transparent, Colors.white, Colors.white],
                  stops: [0, 0.13, 1],
                ).createShader(bounds),
                child: visual,
              )
            : visual;
        final copy = Padding(
          padding: EdgeInsets.all(area.maxWidth < 650 ? 20 : 30),
          child: intro,
        );
        if (!wide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [copy, visual],
          );
        }
        return Row(
          children: [
            Expanded(flex: 11, child: copy),
            Expanded(flex: 9, child: blendedVisual),
          ],
        );
      }),
    );
  }

  Widget _product(Map<String, dynamic> product, {bool horizontal = false}) => EngiProductCard(
    key: ValueKey(product['id']),
    name: '${product['name']}',
    category: '${product['categoryName']}',
    supplier: product['supplierName']?.toString() ?? '',
    price: product['priceNis'],
    imageUrl: _api.resolveCatalogImage(product['imageUrl']),
    reserveTitleSpace: true,
    horizontal: horizontal,
    onDetails: () => widget.onProductDetails('${product['id']}'),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, viewport) {
      return SingleChildScrollView(
        padding: EdgeInsets.all(EngiContent.insetFor(viewport.maxWidth)),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: EngiContent.maxWidth),
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _catalog,
              builder: (context, snapshot) {
                final items = snapshot.data ?? [];
                final preview = latestComponents(items);
                final heroProduct = items.where((p) =>
                  '${p['name']}'.toLowerCase().contains('arduino') &&
                  _api.resolveCatalogImage(p['imageUrl']) != null).firstOrNull
                  ?? preview.firstOrNull;
                return Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _hero(context, heroProduct),
                    const SizedBox(height: 24),
                    Row(children: [
                      Expanded(child: Text('Recently added',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontFamily: 'EngiSerif', fontFamilyFallback: const ['Georgia', 'serif'], fontWeight: FontWeight.w700))),
                      IconButton(
                        tooltip: 'Refresh recently added components',
                        onPressed: snapshot.connectionState == ConnectionState.done
                            ? () => setState(() => _catalog = _loadCatalog())
                            : null,
                        icon: const Icon(Icons.refresh, size: 20),
                      ),
                      TextButton(onPressed: () => widget.onNavigate(2),
                        child: const Text('View marketplace')),
                    ]),
                    const SizedBox(height: 12),
                    if (snapshot.connectionState != ConnectionState.done)
                      const Center(child: CircularProgressIndicator())
                    else if (snapshot.hasError)
                      TextButton(onPressed: () => setState(() => _catalog = _loadCatalog()),
                        child: const Text('Catalog unavailable. Retry'))
                    else if (preview.isEmpty)
                      const Text('No catalog components yet.')
                    else
                      LayoutBuilder(builder: (context, area) {
                        if (area.maxWidth < 600) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final product in preview)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _product(product, horizontal: true),
                                ),
                            ],
                          );
                        }
                        final cols = area.maxWidth >= 650 ? 3 : area.maxWidth >= 400 ? 2 : 1;
                        final width = (area.maxWidth - (cols - 1) * 12) / cols;
                        return Wrap(spacing: 12, runSpacing: 12, children: [
                          for (final product in preview)
                            SizedBox(width: width, height: width < 214 ? 360 : 324,
                              child: _product(product)),
                        ]);
                      }),
                    const SizedBox(height: 28),
                    EngiLatestProject(onBrowse: () => widget.onNavigate(1)),
                    const SizedBox(height: 28),
                    EngiHomeAiTools(onOpen: widget.onAiTool),
                  ],
                );
              },
            ),
          ),
        ),
      );
    });
  }
}
