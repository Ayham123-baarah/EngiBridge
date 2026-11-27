import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_product_card.dart';

void main() {
  for (final width in [280.0, 368.0]) {
    testWidgets('horizontal product card fits $width and opens details', (tester) async {
      var opened = false;
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: Center(child: SizedBox(width: width, child: EngiProductCard(
          name: 'LM8UU Linear Ball Bearing',
          category: 'Mechanical Components',
          supplier: 'TechnoLab', price: 18, imageUrl: null,
          horizontal: true, onDetails: () => opened = true,
        ))),
      )));
      expect(find.text('₪18'), findsOneWidget);
      await tester.tap(find.text('Details'));
      expect(opened, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
