import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_marketplace_storefront.dart';

void main() {
  for (final width in [320.0, 1180.0]) {
    testWidgets('category selector fits $width and supports clearing selection', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      int? selected;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: StatefulBuilder(
        builder: (context, update) => SingleChildScrollView(child: EngiMarketplaceStorefront(
          categories: const [{'id': 1, 'name': 'Sensors'}],
          products: const [{'category_id': 1}],
          selectedCategory: selected,
          onCategory: (id) => update(() => selected = id as int?),
        )),
      ))));
      expect(tester.widget<ChoiceChip>(find.byType(ChoiceChip)).selected, isTrue);
      expect(find.text('1 item'), findsOneWidget);
      await tester.tap(find.text('Sensors'));
      await tester.pumpAndSettle();
      expect(selected, 1);
      expect(tester.widget<ChoiceChip>(find.byType(ChoiceChip)).selected, isFalse);
      await tester.tap(find.text('All components'));
      await tester.pumpAndSettle();
      expect(selected, isNull);
      expect(find.text('View all products'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
