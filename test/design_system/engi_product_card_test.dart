import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/engi_theme.dart';
import 'package:engibridge/design_system/widgets/engi_product_card.dart';

void main() {
  test('formats actual and missing prices', () {
    expect(EngiProductCard.formatPrice('40.00'), '₪40');
    expect(EngiProductCard.formatPrice('12.50'), '₪12.50');
    expect(EngiProductCard.formatPrice(null), 'Price unavailable');
  });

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
