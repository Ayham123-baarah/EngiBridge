import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/services/comparison_store.dart';
import 'package:engibridge/design_system/widgets/engi_comparison.dart';
import 'package:engibridge/design_system/widgets/engi_product_card.dart';

void main() {
  testWidgets('card compare action is independent of details and updates selection bar', (tester) async {
    final store = ComparisonStore();
    addTearDown(store.dispose);
    var opened = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ComparisonScope(
      store: store, child: Column(children: [
        SizedBox(width: 300, height: 310, child: EngiProductCard(
          name: 'Board A', category: 'Boards', supplier: 'Store',
          price: 25, imageUrl: null, marketplace: true, reserveTitleSpace: true,
          isStudentListing: false, favoriteKey: 'catalog:a', onDetails: () => opened++)),
        EngiComparisonBar(store: store),
      ]),
    ))));
    await tester.tap(find.text('Compare'));
    await tester.pumpAndSettle();
    expect(store.contains('catalog:a'), isTrue);
    expect(opened, 0);
    expect(find.text('Compare components (1/4)'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Compare now')).onPressed, isNull);
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(store.items, isEmpty);
    expect(find.text('Compare'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('comparison uses fresh values and marks unavailable items', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: EngiComparisonDialog(
      items: const [
        ComparisonSelection(key: 'catalog:a', name: 'Old name'),
        ComparisonSelection(key: 'listing:b', name: 'Hidden listing'),
      ],
      loader: () async => {
        'catalog:a': {'name': 'Updated board', 'priceNis': '25.00',
          'categoryName': 'Boards', 'supplierName': 'Store'},
      },
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Updated board'), findsOneWidget);
    expect(find.text('Product unavailable'), findsOneWidget);
    expect(find.text('₪25'), findsOneWidget);
    expect(find.text('Not provided'), findsWidgets);
    expect(find.text('Old name'), findsNothing);
    expect(find.text('Hidden listing'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
