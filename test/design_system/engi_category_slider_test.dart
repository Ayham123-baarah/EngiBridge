import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/widgets/engi_marketplace_storefront.dart';

Future<void> mount(WidgetTester tester, {bool reduced = false}) async {
  tester.view.physicalSize = const Size(1180, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(home: MediaQuery(
    data: MediaQueryData.fromView(tester.view).copyWith(disableAnimations: reduced),
    child: Scaffold(body: SingleChildScrollView(child: EngiMarketplaceStorefront(
      categories: List.generate(10, (i) => {'id': i, 'name': 'Category $i'}),
      products: const [], onBrowse: () {}, onCategory: (_) {},
      onBrowseStudents: () {}, onBrowseStores: () {},
      productBuilder: (_, _) => const SizedBox(),
    ))),
  )));
}

void main() {
  testWidgets('five categories rotate and view all expands the real catalog', (tester) async {
    await mount(tester);
    expect(find.text('Category 0'), findsOneWidget);
    expect(find.text('Category 4'), findsOneWidget);
    expect(find.text('Category 5'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pump();
    expect(find.text('Category 0'), findsNothing);
    expect(find.text('Category 5'), findsOneWidget);
    await tester.tap(find.text('View all categories'));
    await tester.pumpAndSettle();
    expect(find.text('Category 0'), findsOneWidget);
    expect(find.text('Category 9'), findsOneWidget);
    await tester.tap(find.text('Show less'));
    await tester.pumpAndSettle();
    expect(find.text('Category 9'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reduced motion displays all categories without autoplay', (tester) async {
    await mount(tester, reduced: true);
    expect(find.text('Category 0'), findsOneWidget);
    expect(find.text('Category 9'), findsOneWidget);
    expect(find.text('View all categories'), findsNothing);
    await tester.pump(const Duration(seconds: 8));
    expect(find.text('Category 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
