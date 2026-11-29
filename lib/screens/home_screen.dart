import 'package:flutter/material.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../design_system/widgets/engi_loading_cards.dart';
import '../design_system/widgets/engi_reveal.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_product_card.dart';
import '../design_system/widgets/engi_hero_slider.dart';
import '../design_system/widgets/engi_latest_project.dart';
import '../design_system/widgets/engi_home_ai_tools.dart';
import 'ai_tools_screen.dart';
import '../utils/latest_components.dart';
import '../services/auth_session.dart';
import '../services/home_products.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onNavigate, required this.onProductDetails, required this.onAiTool, this.catalogRevision = 0});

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

  Widget _product(Map<String, dynamic> product, {bool horizontal = false}) => EngiProductCard(
    key: ValueKey(product['id']),
    name: '${product['name']}',
    category: '${product['categoryName']}',
    supplier: product['isStudentListing'] == true
      ? ['Student', product['supplierName'], product['itemCondition']].whereType<Object>().join(' · ')
      : product['supplierName']?.toString() ?? '',
    price: product['priceNis'],
    imageUrl: product['resolvedImageUrl'] as String?,
    reserveTitleSpace: true,
    horizontal: horizontal,
    marketplace: true,
    onDetails: () => widget.onProductDetails('${product['id']}'),
  );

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
                final preview = latestComponents(items);
                return Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EngiHeroSlider(onNavigate: widget.onNavigate),
                    const SizedBox(height: 24),
                    Row(children: [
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
                    ]),
                    const SizedBox(height: 12),
                    if (snapshot.connectionState != ConnectionState.done)
                      const EngiLoadingCards()
                    else if (snapshot.hasError)
                      TextButton(onPressed: () => setState(() => _catalog = _loadCatalog()),
                        child: const Text('Catalog unavailable. Retry'))
                    else if (preview.isEmpty)
                      const Text('No marketplace products yet.')
                    else
                      LayoutBuilder(builder: (context, area) {
                        if (area.maxWidth < 620) {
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
                        final cols = EngiProductCard.previewColumns(area.maxWidth);
                        final width = (area.maxWidth - (cols - 1) * 16) / cols;
                        return Wrap(spacing: 16, runSpacing: 16, children: [
                          for (final product in preview)
                            SizedBox(width: width, height: EngiProductCard.previewHeight(context, width),
                              child: _product(product)),
                        ]);
                      }),
                    const SizedBox(height: 28),
                    EngiReveal(child: EngiLatestProject(onBrowse: () => widget.onNavigate(1))),
                    const SizedBox(height: 28),
                    EngiReveal(child: EngiHomeAiTools(onOpen: widget.onAiTool)),
                  ],
                );
              },
            ),
      );
    });
  }
}
