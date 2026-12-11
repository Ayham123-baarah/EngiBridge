import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:engibridge/screens/components_screen.dart';
import 'package:engibridge/services/auth_session.dart';
import 'package:engibridge/utils/marketplace_filter.dart';

void main() {
  testWidgets('filter dialog preserves fields and applies source and featured filters', (tester) async {
    tester.view.physicalSize = const Size(1440, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = AuthApi(baseUrl: 'http://localhost:3000', client: MockClient((request) async {
      final List<Map<String, dynamic>> items = switch (request.url.path) {
        '/catalog/categories' => [{'id': 1, 'name': 'Boards'}, {'id': 3, 'name': 'Sensors'}],
        '/catalog/subcategories' => [{'id': 2, 'categoryId': 1, 'name': 'Arduino'}],
        '/catalog/components' => [{'id': 1, 'name': 'Store Arduino', 'categoryId': 1,
          'subcategoryId': 2, 'supplierName': 'Store A', 'priceNis': 30, 'featured': true}],
        '/marketplace/approved' => [{'id': 'a', 'title': 'Student Arduino', 'categoryId': 1,
          'subcategoryId': 2, 'priceIls': 20, 'itemCondition': 'used', 'seller': {'name': 'Member'}}],
        _ => throw StateError('Unexpected route'),
      };
      return http.Response(jsonEncode({'items': items}), 200);
    }));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ComponentsScreen(api: api, initialSearch: 'Arduino'))));
    await tester.pumpAndSettle();
    final scrollbar = find.byWidgetPredicate((w) => w is Scrollbar &&
      w.scrollbarOrientation == ScrollbarOrientation.right);
    expect(scrollbar, findsOneWidget);
    expect(tester.getRect(scrollbar).right, 1440);
    expect(tester.getTopLeft(find.text('Categories')).dx, lessThan(tester.getTopLeft(find.text('Store Arduino')).dx));
    expect(find.text('Store Arduino'), findsOneWidget);
    expect(find.text('Student Arduino'), findsOneWidget);
    final dialog = find.byType(AlertDialog);
    final condition = find.descendant(of: dialog, matching: find.byType(DropdownButton<MarketplaceCondition>));
    final subcategory = find.descendant(of: dialog, matching: find.text('Subcategory'));
    Future<void> openFilters() async {
      await tester.tap(find.widgetWithText(OutlinedButton, 'Filters'));
      await tester.pumpAndSettle();
      expect(dialog, findsOneWidget);
    }
    Future<void> applyFilters() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Apply filters'));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
    }

    await openFilters();
    expect(condition, findsOneWidget);
    expect(subcategory, findsOneWidget);
    expect(tester.widget<DropdownButton<MarketplaceCondition>>(condition).onChanged, isNotNull);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Store products'));
    await tester.pumpAndSettle();
    expect(tester.widget<DropdownButton<MarketplaceCondition>>(condition).onChanged, isNull);
    expect(subcategory, findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(FilterChip, 'Featured only'));
    await tester.tap(find.widgetWithText(FilterChip, 'Featured only'));
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(find.widgetWithText(FilterChip, 'Featured only')).selected, isTrue);
    expect(condition, findsOneWidget);
    await applyFilters();
    expect(find.text('Student Arduino'), findsNothing);
    expect(find.text('Store Arduino'), findsOneWidget);
    expect(find.text('Search: Arduino'), findsOneWidget);
    expect(find.text('Featured'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove Featured filter'));
    await tester.pumpAndSettle();
    expect(find.text('Featured'), findsNothing);
    expect(find.text('Search: Arduino'), findsOneWidget);

    await openFilters();
    expect(tester.widget<DropdownButton<MarketplaceCondition>>(condition).onChanged, isNull);
    await tester.tap(find.text('Reset all'));
    await tester.pumpAndSettle();
    expect(tester.widget<DropdownButton<MarketplaceCondition>>(condition).onChanged, isNotNull);
    await applyFilters();
    expect(find.text('Student Arduino'), findsOneWidget);
    expect(find.text('Search: Arduino'), findsOneWidget);
    await tester.ensureVisible(find.text('Sensors').first);
    await tester.tap(find.text('Sensors').first);
    await tester.pumpAndSettle();
    expect(find.text('No matching components.'), findsOneWidget);
    expect(find.text('Store Arduino'), findsNothing);
    await tester.ensureVisible(find.text('All components'));
    await tester.tap(find.text('All components'));
    await tester.pumpAndSettle();
    expect(find.text('Store Arduino'), findsOneWidget);
    expect(find.text('Marketplace overview'), findsNothing);
    await tester.tap(find.text('Store Arduino'));
    await tester.pumpAndSettle();
    expect(find.text('Back to marketplace'), findsOneWidget);
    await tester.tap(find.text('Back to marketplace'));
    await tester.pumpAndSettle();
    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Store Arduino'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
