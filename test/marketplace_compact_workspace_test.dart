import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/engi_theme.dart';
import 'package:engibridge/design_system/widgets/engi_context_search.dart';
import 'package:engibridge/design_system/widgets/engi_workspace_header.dart';
import 'package:engibridge/design_system/widgets/engi_global_header.dart';
import 'package:engibridge/design_system/widgets/engi_product_card.dart';
import 'package:engibridge/screens/components_screen.dart';
import 'package:engibridge/services/auth_session.dart';

class _CatalogApi extends AuthApi {
  @override
  Future<Map<String, dynamic>> request(String method, String route, {
    Map<String, dynamic>? body, String? accessToken,
  }) async {
    final List<Map<String, dynamic>> items = switch (route) {
      '/catalog/categories' => [
        {'id': 1, 'name': 'Boards', 'sortOrder': 1},
      ],
      '/catalog/subcategories' => [],
      '/marketplace/approved' => [],
      '/catalog/components' => [
        for (var i = 0; i < 12; i++)
          {'id': 'part-$i', 'name': 'Component $i', 'categoryId': 1,
            'priceNis': 40, 'supplierName': 'Test supplier',
            'createdAt': '2026-12-01T00:00:00Z'},
      ],
      _ => throw StateError('Unexpected route: $route'),
    };
    return {'items': items};
  }
}

void main() {
  testWidgets('wide marketplace fits four cards and keeps search and filters functional', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light, home: Scaffold(
      body: ComponentsScreen(api: _CatalogApi()),
    )));
    await tester.pumpAndSettle();
    final grid = tester.widget<SliverGrid>(find.byType(SliverGrid));
    expect((grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount).crossAxisCount, 4);
    expect(find.text('Categories'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text('Filter marketplace'), findsNothing);
    final search = find.widgetWithText(TextField, 'Search components...');
    expect(search, findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Filters'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Filter components'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Student listings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('All products'), findsOneWidget);
    expect(find.byType(EngiProductCard), findsWidgets);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Student listings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(find.text('No matching components.'), findsOneWidget);
    await tester.tap(find.text('Reset search and filters'));
    await tester.pumpAndSettle();
    expect(find.byType(EngiProductCard), findsWidgets);
    await tester.enterText(search, 'Component 11');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    final cards = find.byType(EngiProductCard);
    expect(find.descendant(of: cards, matching: find.text('Component 11')), findsOneWidget);
    expect(find.descendant(of: cards, matching: find.text('Component 2')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('mobile marketplace exposes categories in a separate filter dialog', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light, home: Scaffold(
      body: ComponentsScreen(api: _CatalogApi()),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Categories'), findsNothing);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Filters'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Category'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Boards').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(EngiProductCard), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('shell contextual search is the only Marketplace search and filters real cards', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final binding = EngiContextSearch('Search components...');
    final key = GlobalKey<ComponentsScreenState>();
    final unread = ValueNotifier<int>(0);
    final invitations = ValueNotifier<int>(0);
    final api = _CatalogApi();
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light, home: Scaffold(body: Column(children: [
      EngiGlobalHeader(controller: binding.controller, activePage: 2,
        name: 'Member', unread: unread, invitations: invitations,
        onSearch: (_) {}, onMessages: () {}, onNotifications: () {}, onAccount: (_) {},
        searchOverride: ValueListenableBuilder<String>(valueListenable: binding,
          builder: (_, hint, _) => EngiWorkspaceHeader(
            controller: binding.controller, focusNode: binding.focusNode,
            inline: true, shellField: true, showWelcome: false, hint: hint,
            suggestions: (value) => key.currentState?.searchSuggestions(value) ?? [],
            onSuggestionSelected: (value) => key.currentState?.selectSearchSuggestion(value),
            onChanged: (value) => key.currentState?.searchChanged(value),
            onSubmitted: (value) => key.currentState?.submitSearch(value),
            onClear: () => key.currentState?.clearSearch()))),
      Expanded(child: ComponentsScreen(key: key, api: api, headerSearch: binding)),
    ]))));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('ENGINEERING MARKETPLACE'), findsNothing);
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Sort by'), findsNothing);
    expect(find.byType(EngiProductCard), findsWidgets);
    await tester.enterText(find.byKey(const ValueKey('global-search')), 'Component 11');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    final cards = find.byType(EngiProductCard);
    expect(find.descendant(of: cards, matching: find.text('Component 11')), findsOneWidget);
    expect(find.descendant(of: cards, matching: find.text('Component 2')), findsNothing);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(binding.controller.text, isEmpty);
    expect(find.byType(EngiProductCard), findsWidgets);
    await tester.tap(find.byTooltip('Sort or refresh products'));
    await tester.pumpAndSettle();
    expect(find.text('Refresh products'), findsOneWidget);
    await tester.tap(find.text('Refresh products'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    binding.dispose();
    unread.dispose();
    invitations.dispose();
  });

}
