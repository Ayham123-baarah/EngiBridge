import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_product_card.dart';
import 'package:engibridge/design_system/widgets/engi_marketplace_storefront.dart';

void main() {
  for (final width in [320.0, 1180.0]) {
    testWidgets('marketplace overview fits $width and uses real records', (tester) async {
      tester.view.physicalSize = Size(width, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Object? category;
      var studentBrowsed = false;
      var storeBrowsed = false;
      var browsed = false;
      var featuredBrowsed = false;
      var details = false;
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: SingleChildScrollView(child: EngiMarketplaceStorefront(
          categories: const [{'id': 1, 'name': 'Sensors'}],
          products: const [
            {'catalog_id': 'a', 'name': 'Sensor A', 'category_id': 1,
              'supplier_name': 'Real supplier', 'featured': true, 'price_nis': 12,
              'created_at': '2026-11-01'},
            {'catalog_id': 'b', 'name': 'Sensor B', 'category_id': 1,
              'supplier_name': 'Real supplier', 'featured': false, 'price_nis': 20,
              'created_at': '2026-11-02'},
            {'catalog_id': 's', 'name': 'Student sensor', 'category_id': 1,
              'supplier_name': 'Student A', 'is_student_listing': true, 'price_nis': 15,
              'created_at': '2026-11-03'},
          ],
          onBrowse: () => browsed = true,
          onBrowseFeatured: () => featuredBrowsed = true,
          onCategory: (id) => category = id,
          onBrowseStudents: () => studentBrowsed = true,
          onBrowseStores: () => storeBrowsed = true,
          productBuilder: (product, horizontal) => EngiProductCard(
            name: product['name'].toString(), category: 'Sensors',
            supplier: 'Real supplier', price: product['price_nis'],
            imageUrl: null, horizontal: horizontal, marketplace: true,
            onDetails: () => details = true),
        )),
      )));
      expect(find.text('Sensor A'), findsOneWidget);
      expect(tester.widget<EngiProductCard>(find.byType(EngiProductCard).first).horizontal,
        width < 620);
      expect(find.text('Sensor B'), findsOneWidget);
      expect(find.text('Student sensor'), findsOneWidget);
      expect(find.text('Student marketplace'), findsNothing);
      expect(find.text('Browse components'), findsOneWidget);
      await tester.ensureVisible(find.text('Featured'));
      await tester.tap(find.text('Featured'));
      await tester.pumpAndSettle();
      expect(find.text('Sensor A'), findsOneWidget);
      expect(find.text('Student sensor'), findsNothing);
      await tester.ensureVisible(find.text('View featured products'));
      await tester.tap(find.text('View featured products'));
      expect(featuredBrowsed, isTrue);
      expect(browsed, isFalse);
      expect(find.text('Sensor B'), findsNothing);
      expect(find.text('Find, source, and sell engineering components.'), findsNothing);
      final categoryTile = find.text('Sensors').first;
      await tester.ensureVisible(categoryTile);
      await tester.tap(categoryTile);
      expect(category, 1);
      await tester.ensureVisible(find.text('New arrivals'));
      await tester.tap(find.text('New arrivals'));
      await tester.pumpAndSettle();
      expect(find.text('Sensor B'), findsOneWidget);
      expect(find.text('Student sensor'), findsOneWidget);
      await tester.ensureVisible(find.text('Details').first);
      await tester.tap(find.text('Details').first);
      expect(details, isTrue);
      await tester.ensureVisible(find.text('View all products'));
      await tester.tap(find.text('View all products'));
      expect(browsed, isTrue);
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Student listings'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Student listings'));
      await tester.pumpAndSettle();
      expect(find.text('Student sensor'), findsOneWidget);
      expect(find.text('Sensor A'), findsNothing);
      await tester.ensureVisible(find.text('View student listings'));
      await tester.tap(find.text('View student listings'));
      expect(studentBrowsed, isTrue);
      await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Store products'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Store products'));
      await tester.pumpAndSettle();
      expect(find.text('Student sensor'), findsNothing);
      expect(find.text('Sensor A'), findsOneWidget);
      await tester.ensureVisible(find.text('View store products'));
      await tester.tap(find.text('View store products'));
      expect(storeBrowsed, isTrue);
      expect(find.text('Suppliers'), findsNothing);
      expect(find.text('Browse by category'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
