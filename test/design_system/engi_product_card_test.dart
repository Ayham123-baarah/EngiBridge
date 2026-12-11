import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/engi_theme.dart';
import 'package:engibridge/design_system/widgets/engi_product_card.dart';
import 'package:engibridge/design_system/widgets/engi_browse_layout.dart';
import 'package:engibridge/models/marketplace_listing.dart';
import 'package:engibridge/screens/marketplace_screen.dart';
import 'package:engibridge/services/marketplace_repository.dart';

class _ManagedListings extends MarketplaceRepository {
  int removed = 0;

  @override
  Future<List<MarketplaceListing>> getMyListings() async => const [
    MarketplaceListing(id: 'listing-1', title: 'Arduino Uno', priceIls: 50,
      quantityAvailable: 2, status: 'rejected', rejectionReason: 'Provide a clear photo.'),
  ];

  @override
  Future<void> archiveListing(MarketplaceListing listing) async {
    removed++;
  }
}

void main() {
  testWidgets('my listings uses shared cards and keeps feedback and confirmation', (tester) async {
    final repo = _ManagedListings();
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light,
      home: MarketplaceScreen(repository: repo)));
    await tester.pumpAndSettle();
    expect(find.byType(EngiBrowseCard), findsOneWidget);
    expect(find.byTooltip('Manage listing'), findsOneWidget);
    await tester.ensureVisible(find.text('Details'));
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();
    expect(find.text('Provide a clear photo.'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Remove listing?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.removed, 0);
    expect(find.byType(EngiBrowseCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('browse header actions use the same dimensions', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light,
      home: Scaffold(body: Column(children: [
        EngiBrowseAction(label: 'Sell a component', onPressed: () {}),
        EngiBrowseAction(label: 'Publish a project', onPressed: () {}),
      ]))));
    final buttons = find.byType(FilledButton);
    expect(buttons, findsNWidgets(2));
    expect(tester.getSize(buttons.at(0)), tester.getSize(buttons.at(1)));
    expect(tester.takeException(), isNull);
  });


  test('API photos prefer Flutter rendering with HTML fallback; external photos keep HTML', () {
    expect(EngiProductCard.imageStrategy('http://localhost:3000/media/catalog/photo.webp'),
      WebHtmlElementStrategy.fallback);
    expect(EngiProductCard.imageStrategy('http://localhost:3000/marketplace/id/images/photo.webp'),
      WebHtmlElementStrategy.fallback);
    expect(EngiProductCard.imageStrategy('https://technolab.ps/photo.jpg'),
      WebHtmlElementStrategy.prefer);
  });
  test('formats actual and missing prices', () {
    expect(EngiProductCard.formatPrice('40.00'), '₪40');
    expect(EngiProductCard.formatPrice('12.50'), '₪12.50');
    expect(EngiProductCard.formatPrice(null), 'Price unavailable');
  });

  testWidgets('source label and independent seller and preview actions', (tester) async {
    var details = 0;
    var seller = 0;
    var preview = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
      child: SizedBox(width: 300, height: 286, child: EngiProductCard(
        name: 'Arduino', category: 'Boards', supplier: 'Student A',
        price: 40, imageUrl: null, marketplace: true, reserveTitleSpace: true,
        isStudentListing: true, condition: 'Used',
        onDetails: () => details++, onSeller: () => seller++,
        onQuickView: () => preview++,
      )),
    ))));
    expect(find.text('Student listing'), findsOneWidget);
    await tester.tap(find.text('Student A · Used'));
    await tester.tap(find.byTooltip('Quick view'));
    expect(seller, 1);
    expect(preview, 1);
    expect(details, 0);
    await tester.tap(find.text('Arduino'));
    expect(details, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact home cards retain a useful photo area and footer', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: EngiTheme.light,
      home: Scaffold(body: Center(child: SizedBox(width: 280, height: 286,
        child: EngiProductCard(
          name: 'Arduino Uno R4 WiFi', category: 'Microcontrollers & Boards',
          supplier: 'Student A', price: 50, imageUrl: null,
          marketplace: true, reserveTitleSpace: true, isStudentListing: true,
          onDetails: () {}, onQuickView: () {},
        ),
      )))));
    expect(tester.getSize(find.byKey(const ValueKey('browse-card-media'))).height,
      greaterThanOrEqualTo(110));
    expect(find.text('₪50').hitTestable(), findsOneWidget);
    expect(find.text('Details').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final width in [190.0, 300.0]) {
    testWidgets('editorial marketplace card preserves price and actions at $width', (tester) async {
      var opened = 0;
      await tester.pumpWidget(MaterialApp(theme: EngiTheme.light, home: Scaffold(body: Center(
        child: SizedBox(width: width, height: 382, child: EngiProductCard(
          name: 'LM8UU Linear Ball Bearing', category: 'Mechanical Components',
          supplier: 'TechnoLab', price: 18, imageUrl: null,
          marketplace: true, reserveTitleSpace: true, isStudentListing: false,
          onDetails: () => opened++,
        )),
      ))));
      expect(find.byKey(const ValueKey('marketplace-editorial-card')), findsOneWidget);
      expect(find.text('Store product'), findsOneWidget);
      expect(find.text('₪18'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_outward), findsNothing);
      await tester.tap(find.text('Details'));
      expect(opened, 1);
      expect(tester.takeException(), isNull);
    });
  }

  for (final width in [170.0, 300.0]) {
    testWidgets('product card fits width $width and opens details', (tester) async {
      var opened = 0;
      await tester.pumpWidget(MaterialApp(
        theme: EngiTheme.light,
        home: Scaffold(body: Center(child: SizedBox(
          width: width, height: width < 214 ? 360 : 324,
          child: EngiProductCard(
            name: 'Long electronic component name',
            category: 'Microcontrollers & Boards',
            supplier: 'Test supplier',
            price: '40.00',
            imageUrl: null,
            onDetails: () => opened++,
            reserveTitleSpace: true,
          ),
        ))),
      ));
      expect(find.text('₪40'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_outward), findsNothing);
      await tester.tap(find.text('Details'));
      expect(opened, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
