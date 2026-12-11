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
      expect(find.byType(ChoiceChip), findsNothing);
      await tester.ensureVisible(find.text('Technical specifications'));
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
  testWidgets('buyer gets in-app messaging and WhatsApp only when shared', (tester) async {
    var messages = 0;
    var whatsapp = 0;
    var profile = 0;
    Future<void> mount(bool allowed, {bool own = false}) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: SingleChildScrollView(child: EngiProductDetails(
          name: 'Motor', category: 'Motors', price: '₪50',
          description: 'A used motor', supplier: 'Student seller',
          image: const Icon(Icons.memory), hasImage: true, isStudentListing: true,
          isOwnListing: own, showCategory: false,
          onMessageSeller: () => messages++, onContactSeller: () => whatsapp++,
          onSellerProfile: () => profile++, contactAvailable: Future.value(allowed),
          condition: 'Used', quantity: '1', onManageListing: () {},
        )),
      )));
      await tester.pumpAndSettle();
    }
    await mount(false);
    expect(find.text('Contact via WhatsApp'), findsNothing);
    await tester.ensureVisible(find.text('Message seller'));
    await tester.tap(find.text('Message seller'));
    expect(messages, 1);
    await tester.ensureVisible(find.text('View profile'));
    await tester.tap(find.text('View profile'));
    expect(profile, 1);
    await mount(true);
    await tester.ensureVisible(find.text('Contact via WhatsApp'));
    await tester.tap(find.text('Contact via WhatsApp'));
    expect(whatsapp, 1);
    await mount(true, own: true);
    expect(find.text('Manage my listings'), findsOneWidget);
    expect(find.text('Message seller'), findsNothing);
    expect(find.text('Contact via WhatsApp'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('favorite stays at the trailing edge of the summary', (tester) async {
    tester.view.physicalSize = const Size(1180, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: EngiProductDetails(
        name: 'Component', category: 'Boards', price: '₪20', description: 'Description',
        supplier: 'Supplier', image: const Icon(Icons.memory), hasImage: true,
        isStudentListing: false, showCategory: false,
        favorite: IconButton(key: const ValueKey('detail-favorite'),
          onPressed: () {}, icon: const Icon(Icons.favorite_border)),
      ),
    ))));
    final favorite = tester.getRect(find.byKey(const ValueKey('detail-favorite')));
    final summary = tester.getRect(find.byType(Card).at(1));
    expect(summary.right - favorite.right, lessThanOrEqualTo(24));
    expect(find.text('Boards'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('related and recently viewed cards use the same fixed column width', (tester) async {
    tester.view.physicalSize = const Size(1180, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: EngiProductDetails(
        name: 'Component', category: 'Boards', price: '₪20', description: 'Description',
        supplier: 'Supplier', image: const Icon(Icons.memory), hasImage: true,
        isStudentListing: false, specifications: const ['Voltage: 5 V', 'Additional note'],
        relatedCards: List.generate(4, (i) => SizedBox(key: ValueKey('related-$i'))),
        recentCards: const [SizedBox(key: ValueKey('recent'))],
      ),
    ))));
    expect(find.text('Additional note'), findsOneWidget);
    final first = find.byKey(const ValueKey('related-0'));
    final fourth = find.byKey(const ValueKey('related-3'));
    expect(tester.getTopLeft(first).dy, closeTo(tester.getTopLeft(fourth).dy, .1));
    expect(tester.getSize(first), tester.getSize(find.byKey(const ValueKey('recent'))));
    expect(tester.takeException(), isNull);
  });

}
