import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_product_details.dart';
import 'package:engibridge/design_system/widgets/engi_product_card.dart';

void main() {
  for (final width in [320.0, 1050.0]) {
    testWidgets('supplier details fit $width and open the supplier link', (tester) async {
      tester.view.physicalSize = Size(width, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var opened = false;
      var relatedOpened = false;
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: SingleChildScrollView(child: Padding(
          padding: const EdgeInsets.all(16),
          child: EngiProductDetails(
            name: 'Arduino Uno R3', category: 'Microcontrollers / Arduino',
            price: '₪40', description: 'Development board.',
            supplier: 'TechnoLab', image: const Icon(Icons.memory),
            hasImage: true, isStudentListing: false,
            onSupplierLink: () => opened = true,
            specifications: const ['Voltage: 5 V'],
            relatedCards: [EngiProductCard(name: 'Related sensor',
              category: 'Sensors', supplier: 'TechnoLab', price: 20,
              imageUrl: null, marketplace: true, isStudentListing: false,
              reserveTitleSpace: true, onDetails: () => relatedOpened = true)],
            recentCards: [EngiProductCard(name: 'Recently viewed motor',
              category: 'Motors', supplier: 'Student', price: 15,
              imageUrl: null, marketplace: true, isStudentListing: true,
              reserveTitleSpace: true, onDetails: () {})],
          ),
        )),
      )));
      expect(find.text('Arduino Uno R3'), findsOneWidget);
      expect(find.text('₪40'), findsOneWidget);
      expect(find.text('Development board.'), findsOneWidget);
      expect(find.text('Available quantity'), findsNothing);
      await tester.ensureVisible(find.text('View supplier product'));
      await tester.tap(find.text('View supplier product'));
      expect(opened, isTrue);
      if (width >= 740) {
        final panels = find.byType(Card);
        expect(tester.getSize(panels.at(0)).height,
          closeTo(tester.getSize(panels.at(1)).height, 0.1));
      }
      await tester.ensureVisible(find.text('Specifications'));
      await tester.tap(find.text('Specifications'));
      await tester.pumpAndSettle();
      expect(find.text('5 V'), findsOneWidget);
      await tester.ensureVisible(find.text('Related sensor'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Related sensor'));
      expect(relatedOpened, isTrue);
      await tester.ensureVisible(find.text('Recently viewed motor'));
      await tester.pumpAndSettle();
      expect(find.text('Recently viewed'), findsOneWidget);
      expect(tester.getSize(find.byType(EngiProductCard).last).height.isFinite, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('student listing uses actual condition and quantity', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(
      body: SingleChildScrollView(child: EngiProductDetails(
        name: 'Used motor', category: 'Student listing', price: '₪20',
        description: '', supplier: 'Student seller',
        image: Icon(Icons.memory), hasImage: false, isStudentListing: true,
        condition: 'USED', quantity: '2',
      )),
    )));
    expect(find.text('USED'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('No product photo available'), findsOneWidget);
    expect(find.text('View supplier product'), findsNothing);
    expect(find.text('Related components'), findsNothing);
    expect(find.text('Description not available yet.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
