import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/engi_theme.dart';
import 'package:engibridge/design_system/widgets/engi_product_card.dart';

void main() {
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
      await tester.tap(find.text('Details'));
      expect(opened, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
